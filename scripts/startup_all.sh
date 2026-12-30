#!/bin/zsh
# ------------------------------------------------------------------------------------------------
# Start up the network, the ops EKS cluster and everything that runs on it -- the reverse of
# shutdown_all.sh.
#
#   scripts/startup_all.sh                 # asks for confirmation, then applies
#   scripts/startup_all.sh --dry-run       # plan only; changes nothing
#   scripts/startup_all.sh --vpn           # also start the Client VPN (off by default)
#   scripts/startup_all.sh --dry-run --vpn
#
# After the cluster is up, your kubeconfig ($KUBECONFIG, else ~/.kube/config) is updated to point at
# it, authenticating as AWS profile $KUBE_PROFILE (default terraform@fgt). Not in a dry run.
#
# Dry-run plans use -lock=false: they only read state, so they shouldn't wait on (or be blocked by)
# a real apply, and can't leave a stale lock behind if interrupted.
#
# Applies both VPCs, client-vpn (only with --vpn), and every unit under
# config/dev/aws/us-east-2/eks/clusters/ops. Without --vpn, client-vpn is left as it is: not
# created, and not destroyed if it's already up.
# The TGW, ACM, Route53 and other shared units must already exist -- these units read their outputs.
#
# `terragrunt run --all apply` on ops/ would get the dependency order right but not the timing, so
# this goes in phases:
#   0. Network: vpc/main (the primary VPC: it creates the private Route 53 zone and hosts the DNS
#      resolver), then vpc/shared-services (joins that zone), then, with --vpn, client-vpn (its DNS
#      servers are main's resolver). client-vpn can take ~30+ minutes: AWS is slow to activate its
#      route/rule.
#   1. The cluster.
#   2. Cluster-wide config: node-pools first, so every node from here on lands in a public subnet
#      (the private ones have no NAT, so pods there can't reach GitHub, SSM, Route53, ...), plus
#      the gp3 StorageClass and alb IngressClass that workloads' volumes and Ingresses need.
#   3. Add-ons: external-dns, then monitoring: the Grafana Cloud Secret (alloy/secrets, from SSM),
#      kube-state-metrics and Grafana Alloy.
#   4. Atlantis (its namespace and Secrets, copied from SSM, then the release). Then wait until it's reachable over HTTPS.
# All applies are idempotent, so re-running after a failure picks up where it stopped.
# ------------------------------------------------------------------------------------------------
set -euo pipefail

REPO=${0:A:h:h}
ENV_DIR=$REPO/config/dev/aws/us-east-2
OPS=$ENV_DIR/eks/clusters/ops
REGION=us-east-2
CLUSTER=ops
ATLANTIS_HOST=atlantis.firegoattech.com
WAIT_SECS=600
# AWS profile your own kubeconfig entry for the cluster authenticates as (kubectl, kubens, ...).
KUBE_PROFILE=${KUBE_PROFILE:-terraform@fgt}

DRY_RUN=false
START_VPN=false
for arg in "$@"; do
  case $arg in
    --dry-run) DRY_RUN=true ;;
    --vpn)     START_VPN=true ;;
    -h|--help) print "usage: ${0:t} [--dry-run] [--vpn]"; exit 0 ;;
    *)         print -u2 "usage: ${0:t} [--dry-run] [--vpn]"; exit 2 ;;
  esac
done

log()  { print -P "%F{cyan}==>%f $*" }
warn() { print -P "%F{yellow}WARN:%f $*" >&2 }
die()  { print -P "%F{red}ERROR:%f $*" >&2; exit 1 }

# One unit (its own folder only, not the units nested under it).
apply_unit() {
  log "  ${1#$ENV_DIR/}"
  if $DRY_RUN; then
    terragrunt run --non-interactive --working-dir "$1" -- plan -lock=false
  else
    terragrunt run --non-interactive --working-dir "$1" -- apply -auto-approve
  fi
}

# A folder and every unit under it, in dependency order.
apply_stack() {
  log "  ${1#$ENV_DIR/} (and everything under it)"
  if $DRY_RUN; then
    terragrunt run --all --non-interactive --working-dir "$1" -- plan -lock=false
  else
    terragrunt run --all --non-interactive --working-dir "$1" -- apply
  fi
}

# wait_until <description> <command...>: re-runs the command every 10s until it succeeds.
wait_until() {
  local what=$1; shift
  local waited=0
  log "waiting: $what"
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
# ACTIVE, CREATING, UPDATING, DELETING, FAILED, ... or NONE if there's no cluster.
cluster_status() {
  aws eks describe-cluster --name $CLUSTER --region $REGION --query cluster.status --output text 2>/dev/null || echo NONE
}
STATUS=$(cluster_status)

log "AWS identity: $IDENTITY"
log "Cluster:      $CLUSTER ($REGION), status: $STATUS"
log "Client VPN:   $($START_VPN && echo start || echo "skip (pass --vpn to start it)")"
[[ $STATUS == FAILED ]] && die "cluster is in FAILED state; fix or delete it by hand first"

if $DRY_RUN; then
  log "DRY RUN: running 'plan' only; nothing will be changed"
  if [[ $STATUS != ACTIVE ]]; then
    # The in-cluster units read the cluster's outputs (no mocks) and need to reach it, so they
    # can't be planned until it's up.
    log "Phase 0: network"
    apply_unit "$ENV_DIR/vpc/main"
    apply_unit "$ENV_DIR/vpc/shared-services"
    $START_VPN && apply_unit "$ENV_DIR/client-vpn"
    log "Phase 1: cluster"
    apply_unit "$OPS"
    log "DRY RUN stopped after phase 1: the other phases can't be planned until the cluster is ACTIVE"
    exit 0
  fi
else
  print
  VPN_TEXT=""
  $START_VPN && VPN_TEXT=", the Client VPN"
  read -q "?Start up the VPCs${VPN_TEXT}, the '$CLUSTER' cluster and everything on it? [y/N] " || { print; die "aborted" }
  print
fi

# --- phase 0: network ----------------------------------------------------------------------------
# Idempotent: on a normal restart after shutdown this creates everything; if the network is already
# up, these are no-op applies.
log "Phase 0: network"
apply_unit "$ENV_DIR/vpc/main"
apply_unit "$ENV_DIR/vpc/shared-services"
if $START_VPN; then
  apply_unit "$ENV_DIR/client-vpn"
else
  log "  client-vpn: skipped (pass --vpn to start it)"
fi

# --- phase 1: the cluster ------------------------------------------------------------------------
# Don't start while a previous create/update/delete is still running: applying against a cluster
# that's mid-delete plans against something about to disappear.
case $STATUS in
  DELETING)          log "waiting for the previous cluster to finish deleting"
                     aws eks wait cluster-deleted --name $CLUSTER --region $REGION ;;
  CREATING|UPDATING) log "waiting for the cluster to finish $STATUS"
                     aws eks wait cluster-active  --name $CLUSTER --region $REGION ;;
esac

log "Phase 1: cluster"
apply_unit "$OPS"
$DRY_RUN || aws eks wait cluster-active --name $CLUSTER --region $REGION

# Point the user's own kubeconfig ($KUBECONFIG, else ~/.kube/config) at the new cluster: a recreated
# cluster gets a new endpoint, so the old entry stops resolving. Done here, before the remaining
# phases, so it's fresh even if one of them fails. The entry runs get-token as KUBE_PROFILE, which
# must be in the cluster's access entries (cluster_admins in cluster_config.hcl).
if ! $DRY_RUN; then
  log "Updating your kubeconfig for '$CLUSTER' (as AWS profile $KUBE_PROFILE)"
  aws eks update-kubeconfig --name $CLUSTER --region $REGION --profile "$KUBE_PROFILE" >/dev/null \
    || warn "couldn't update your kubeconfig; run: aws eks update-kubeconfig --name $CLUSTER --region $REGION --profile $KUBE_PROFILE"
fi

# The script's own throwaway kubeconfig, using the script's credentials rather than KUBE_PROFILE.
# Created after phase 1, since a recreated cluster gets a new endpoint.
export KUBECONFIG=$(mktemp -t ops-kubeconfig)
trap 'rm -f "$KUBECONFIG"' EXIT
aws eks update-kubeconfig --name $CLUSTER --region $REGION --kubeconfig "$KUBECONFIG" >/dev/null

# --- phase 2: cluster-wide config ------------------------------------------------------------------
log "Phase 2: node pools, storage class, ingress class"
apply_unit "$OPS/node-pools"
apply_unit "$OPS/storage-class"
apply_unit "$OPS/alb-ingress-class"

# A failed Helm release isn't in OpenTofu state, so applying it again fails with "cannot re-use a
# name that is still in use". Stop and say so, rather than deleting anything automatically.
FAILED=$(kubectl get secret -A -l 'owner=helm,status in (failed,pending-install,pending-upgrade)' \
  -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.labels.name} ({.metadata.labels.status}){"\n"}{end}' 2>/dev/null)
if [[ -n $FAILED ]]; then
  die "Helm releases stuck from an earlier failed apply:\n$FAILED\nRemove each with 'helm -n <namespace> uninstall <name>', then re-run this script."
fi

# --- phase 3: add-ons ------------------------------------------------------------------------------
log "Phase 3: external-dns, monitoring (kube-state-metrics, Alloy)"
apply_unit "$OPS/external-dns"
apply_unit "$OPS/alloy/secrets"
apply_unit "$OPS/kube-state-metrics"
apply_unit "$OPS/alloy"

# --- phase 4: Atlantis -----------------------------------------------------------------------------
log "Phase 4: Atlantis"
apply_stack "$OPS/atlantis"

if $DRY_RUN; then
  log "DRY RUN complete: nothing was changed"
  exit 0
fi

# Public DNS (1.1.1.1), since a local resolver can cache the old answer or invent one (a VPN's
# DNS may answer for names that don't exist).
alb_active() {
  local host
  host=$(kubectl -n atlantis get ingress atlantis -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)
  [[ -n $host ]] && [[ $(aws elbv2 describe-load-balancers --region $REGION \
    --query "LoadBalancers[?DNSName=='$host'].State.Code" --output text) == active ]]
}
dns_resolves() { [[ -n $(dig +short $ATLANTIS_HOST @1.1.1.1) ]] }
https_healthy() {
  local ip
  ip=$(dig +short $ATLANTIS_HOST @1.1.1.1 | head -1)
  [[ $(curl -s -o /dev/null -w '%{http_code}' --max-time 10 \
    --resolve "$ATLANTIS_HOST:443:$ip" "https://$ATLANTIS_HOST/healthz") == 200 ]]
}
wait_until "Atlantis load balancer active"               alb_active
wait_until "$ATLANTIS_HOST in DNS (external-dns)"        dns_resolves
wait_until "https://$ATLANTIS_HOST/healthz returns 200"  https_healthy

log "Startup complete: https://$ATLANTIS_HOST"
