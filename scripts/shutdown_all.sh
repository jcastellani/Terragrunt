#!/bin/zsh
# ------------------------------------------------------------------------------------------------
# Shut down the ops EKS cluster, everything running on it, and the network under it.
#
#   scripts/shutdown_all.sh             # asks for confirmation, then destroys
#   scripts/shutdown_all.sh --dry-run   # plan -destroy only; changes nothing
#
# Dry-run plans use -lock=false: they only read state, so they shouldn't wait on (or be blocked by)
# a real apply, and can't leave a stale lock behind if interrupted.
#
# Destroys every unit under config/dev/aws/us-east-2/eks/clusters/ops (including the cluster), then
# client-vpn and both VPCs. The TGW, ACM, Route53 and other shared units are left alone.
#
# Four phases, because some resources only get cleaned up while the things above them still exist:
#   1. ops/atlantis (and ./secrets): deleting its Ingress makes EKS delete the ALB, deleting its
#      PVC deletes the EBS volume, and external-dns (still running) deletes its DNS records. We
#      wait for all three -- if the cluster goes first, they're orphaned.
#   2. Everything else under ops/, in reverse dependency order, ending with the cluster itself.
#   3. client-vpn: it depends on vpc/main (its DNS servers are main's resolver).
#   4. The VPCs: vpc/shared-services first (it's associated with main's private Route 53 zone),
#      then vpc/main, once the cluster's nodes are gone from it.
#
# Safe to re-run after a partial shutdown: if the cluster is already gone, phases 1-2 are skipped
# and it carries on with the network.
# ------------------------------------------------------------------------------------------------
set -euo pipefail

REPO=${0:A:h:h}
ENV_DIR=$REPO/config/dev/aws/us-east-2
OPS=$ENV_DIR/eks/clusters/ops
REGION=us-east-2
CLUSTER=ops
WAIT_SECS=600

DRY_RUN=false
[[ ${1:-} == --dry-run ]] && DRY_RUN=true

log()  { print -P "%F{cyan}==>%f $*" }
warn() { print -P "%F{yellow}WARN:%f $*" >&2 }
die()  { print -P "%F{red}ERROR:%f $*" >&2; exit 1 }

# Runs `terragrunt run --all` on a folder: `destroy`, or `plan -destroy` in dry-run mode.
destroy_stack() {
  local dir=$1
  if $DRY_RUN; then
    terragrunt run --all --non-interactive --working-dir "$dir" -- plan -destroy -lock=false
  else
    terragrunt run --all --non-interactive --working-dir "$dir" -- destroy
  fi
}

# One unit (its own folder only). Used for units outside ops/, whose order is set here.
destroy_unit() {
  log "  ${1#$ENV_DIR/}"
  if $DRY_RUN; then
    terragrunt run --non-interactive --working-dir "$1" -- plan -destroy -lock=false
  else
    terragrunt run --non-interactive --working-dir "$1" -- destroy -auto-approve
  fi
}

# wait_until <description> <command...>: re-runs the command every 10s until it succeeds.
wait_until() {
  local what=$1; shift
  local waited=0
  until "$@"; do
    (( waited >= WAIT_SECS )) && { warn "gave up waiting for: $what (check it by hand)"; return 0 }
    sleep 10; (( waited += 10 ))
  done
  log "done: $what"
}

# --- preflight ------------------------------------------------------------------------------------
command -v terragrunt >/dev/null || die "terragrunt not found"
command -v kubectl    >/dev/null || die "kubectl not found"

IDENTITY=$(aws sts get-caller-identity --query Arn --output text) || die "no AWS credentials"
STATUS=$(aws eks describe-cluster --name $CLUSTER --region $REGION --query cluster.status --output text 2>/dev/null || echo NONE)
case $STATUS in
  ACTIVE)   CLUSTER_UP=true ;;
  NONE)     CLUSTER_UP=false ;;
  DELETING) if $DRY_RUN; then
              CLUSTER_UP=false
            else
              log "waiting for the cluster to finish deleting"
              aws eks wait cluster-deleted --name $CLUSTER --region $REGION
              CLUSTER_UP=false
            fi ;;
  *)        die "cluster '$CLUSTER' is $STATUS; wait until it's ACTIVE (or gone) and re-run" ;;
esac

ALB_HOSTS=() DNS_NAMES=() EBS_VOLUMES=()
if $CLUSTER_UP; then
  # A throwaway kubeconfig, so the user's own isn't touched.
  export KUBECONFIG=$(mktemp -t ops-kubeconfig)
  trap 'rm -f "$KUBECONFIG"' EXIT
  aws eks update-kubeconfig --name $CLUSTER --region $REGION --kubeconfig "$KUBECONFIG" >/dev/null

  # Record what phase 1 should clean up, so we can wait for exactly those things to disappear.
  ALB_HOSTS=(${(f)"$(kubectl get ingress -A -o jsonpath='{range .items[*]}{.status.loadBalancer.ingress[0].hostname}{"\n"}{end}' 2>/dev/null)"})
  DNS_NAMES=(${(f)"$(kubectl get ingress -A -o jsonpath='{range .items[*]}{range .spec.rules[*]}{.host}{"\n"}{end}{end}' 2>/dev/null)"})
  EBS_VOLUMES=(${(f)"$(kubectl get pv -o jsonpath='{range .items[*]}{.spec.csi.volumeHandle}{"\n"}{end}' 2>/dev/null)"})
fi

log "AWS identity:  $IDENTITY"
if $CLUSTER_UP; then
  log "Cluster:       $CLUSTER ($REGION)"
  log "Load balancers to be removed: ${ALB_HOSTS:-none}"
  log "DNS names to be removed:      ${DNS_NAMES:-none}"
  log "EBS volumes to be removed:    ${EBS_VOLUMES:-none}"
else
  log "Cluster:       $CLUSTER ($REGION) doesn't exist; skipping phases 1-2"
fi
log "Then:          client-vpn, vpc/shared-services, vpc/main"

if $DRY_RUN; then
  log "DRY RUN: running 'plan -destroy' only; nothing will be changed"
else
  print
  read -q "?Destroy the '$CLUSTER' cluster, the Client VPN and both VPCs? [y/N] " || { print; die "aborted" }
  print
fi

if $CLUSTER_UP; then
  # --- phase 1: workloads that own AWS resources -------------------------------------------------
  log "Phase 1: ops/atlantis"
  destroy_stack "$OPS/atlantis"

  if ! $DRY_RUN; then
    alb_gone() {
      local host
      for host in $ALB_HOSTS; do
        [[ -n $(aws elbv2 describe-load-balancers --region $REGION \
          --query "LoadBalancers[?DNSName=='$host'].LoadBalancerArn" --output text) ]] && return 1
      done
      return 0
    }
    ebs_gone() {
      local vol
      for vol in $EBS_VOLUMES; do
        aws ec2 describe-volumes --region $REGION --volume-ids $vol >/dev/null 2>&1 && return 1
      done
      return 0
    }
    dns_gone() {
      local name zone
      for name in $DNS_NAMES; do
        zone=$(aws route53 list-hosted-zones-by-name --dns-name ${name#*.} \
          --query 'HostedZones[0].Id' --output text)
        [[ -n $(aws route53 list-resource-record-sets --hosted-zone-id $zone \
          --query "ResourceRecordSets[?Name=='$name.' && (Type=='A' || Type=='AAAA')].Name" \
          --output text) ]] && return 1
      done
      return 0
    }
    (( ${#ALB_HOSTS} ))    && wait_until "load balancers deleted"         alb_gone
    (( ${#EBS_VOLUMES} ))  && wait_until "EBS volumes deleted"            ebs_gone
    (( ${#DNS_NAMES} ))    && wait_until "DNS records removed by external-dns" dns_gone
  fi

  # --- phase 2: everything else, ending with the cluster -----------------------------------------
  log "Phase 2: everything else under ops/, then the cluster"
  destroy_stack "$OPS"
fi

# --- phase 3: client-vpn --------------------------------------------------------------------------
log "Phase 3: client-vpn"
destroy_unit "$ENV_DIR/client-vpn"

# --- phase 4: the VPCs ----------------------------------------------------------------------------
log "Phase 4: VPCs"
if ! $DRY_RUN; then
  # EKS Auto Mode nodes can outlive the cluster briefly; their ENIs would block subnet deletion.
  MAIN_VPC=$(aws ec2 describe-vpcs --region $REGION --filters Name=tag:Name,Values=main \
    --query 'Vpcs[0].VpcId' --output text)
  nodes_gone() {
    [[ -z $(aws ec2 describe-instances --region $REGION \
      --filters Name=vpc-id,Values=$MAIN_VPC Name=instance-state-name,Values=pending,running,stopping,shutting-down \
      --query 'Reservations[].Instances[].InstanceId' --output text) ]]
  }
  [[ $MAIN_VPC != None ]] && wait_until "cluster nodes gone from vpc/main" nodes_gone
fi
destroy_unit "$ENV_DIR/vpc/shared-services"
destroy_unit "$ENV_DIR/vpc/main"

if $DRY_RUN; then
  log "DRY RUN complete: nothing was changed"
else
  log "Shutdown complete. To bring it back: scripts/startup_all.sh"
fi
