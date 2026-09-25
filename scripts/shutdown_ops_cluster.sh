#!/bin/zsh
# ------------------------------------------------------------------------------------------------
# Shut down the ops EKS cluster and everything running on it.
#
#   scripts/shutdown_ops_cluster.sh             # asks for confirmation, then destroys
#   scripts/shutdown_ops_cluster.sh --dry-run   # plan -destroy only; changes nothing
#
# Dry-run plans use -lock=false: they only read state, so they shouldn't wait on (or be blocked by)
# a real apply, and can't leave a stale lock behind if interrupted.
#
# Destroys every unit under config/dev/aws/us-east-2/eks/clusters/ops, including the cluster.
# Units outside that folder (VPC, TGW, ACM, Route53, ...) are left alone, even though ops units
# depend on them.
#
# Two phases, because some cluster workloads own AWS resources that only get cleaned up while the
# cluster is still running:
#   1. ops/atlantis (and ./secrets): deleting its Ingress makes EKS delete the ALB, deleting its
#      PVC deletes the EBS volume, and external-dns (still running) deletes its DNS records. We
#      wait for all three -- if the cluster goes first, they're orphaned.
#   2. Everything else under ops/, in reverse dependency order, ending with the cluster itself.
# ------------------------------------------------------------------------------------------------
set -euo pipefail

REPO=${0:A:h:h}
OPS=$REPO/config/dev/aws/us-east-2/eks/clusters/ops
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
  ACTIVE) ;;
  NONE)   die "cluster '$CLUSTER' doesn't exist; nothing to shut down (in-cluster units can't be destroyed without it)" ;;
  *)      die "cluster '$CLUSTER' is $STATUS; wait until it's ACTIVE (or gone) and re-run" ;;
esac

# A throwaway kubeconfig, so the user's own isn't touched.
export KUBECONFIG=$(mktemp -t ops-kubeconfig)
trap 'rm -f "$KUBECONFIG"' EXIT
aws eks update-kubeconfig --name $CLUSTER --region $REGION --kubeconfig "$KUBECONFIG" >/dev/null

# Record what phase 1 should clean up, so we can wait for exactly those things to disappear.
ALB_HOSTS=(${(f)"$(kubectl get ingress -A -o jsonpath='{range .items[*]}{.status.loadBalancer.ingress[0].hostname}{"\n"}{end}' 2>/dev/null)"})
DNS_NAMES=(${(f)"$(kubectl get ingress -A -o jsonpath='{range .items[*]}{range .spec.rules[*]}{.host}{"\n"}{end}{end}' 2>/dev/null)"})
EBS_VOLUMES=(${(f)"$(kubectl get pv -o jsonpath='{range .items[*]}{.spec.csi.volumeHandle}{"\n"}{end}' 2>/dev/null)"})

log "AWS identity:  $IDENTITY"
log "Cluster:       $CLUSTER ($REGION)"
log "Load balancers to be removed: ${ALB_HOSTS:-none}"
log "DNS names to be removed:      ${DNS_NAMES:-none}"
log "EBS volumes to be removed:    ${EBS_VOLUMES:-none}"

if $DRY_RUN; then
  log "DRY RUN: running 'plan -destroy' only; nothing will be changed"
else
  print
  read -q "?Destroy the '$CLUSTER' cluster and everything on it? [y/N] " || { print; die "aborted" }
  print
fi

# --- phase 1: workloads that own AWS resources ---------------------------------------------------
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

# --- phase 2: everything else, ending with the cluster -------------------------------------------
log "Phase 2: everything else under ops/, then the cluster"
destroy_stack "$OPS"

if $DRY_RUN; then
  log "DRY RUN complete: nothing was changed"
else
  log "Shutdown complete. To bring it back: terragrunt run --all apply --working-dir $OPS"
fi
