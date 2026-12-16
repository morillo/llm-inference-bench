#!/usr/bin/env bash
# Try each instance type in each zone until one launches, then save that choice in infra/terraform.tfvars.
# Each attempt is interrupted after 180 seconds (the AWS provider retries "no capacity" for ~10 minutes on its own).
# One Ctrl-C stops the whole script, not just the current attempt.
# Usage: scripts/launch-any.sh                (spot, g6.xlarge then g6.2xlarge, zones c, a, b)
#        USE_SPOT=false scripts/launch-any.sh (on-demand, once quota L-DB2E81BA is approved)
set -uo pipefail
trap 'echo; echo "Interrupted: stopping all attempts."; exit 130' INT
cd "$(dirname "$0")/.."
# shellcheck disable=SC1091
source .env
REGION=${AWS_REGION:?set AWS_REGION in .env}
MYIP="$(curl -s https://checkip.amazonaws.com)/32"
SPOT=${USE_SPOT:-true}
for TYPE in ${TYPES:-g6.xlarge g6.2xlarge}; do
  for AZ in ${ZONES:-${REGION}c ${REGION}a ${REGION}b}; do
    echo "== trying $TYPE in $AZ (spot=$SPOT), giving up after 180 seconds =="
    if gtimeout --signal=INT --kill-after=60 180 \
        terraform -chdir=infra apply -auto-approve \
          -var "region=$REGION" -var "az=$AZ" -var "instance_type=$TYPE" \
          -var "use_spot=$SPOT" -var "my_ip=$MYIP"; then
      cat > infra/terraform.tfvars <<TFVARS
region        = "$REGION"
az            = "$AZ"
instance_type = "$TYPE"
use_spot      = $SPOT
my_ip         = "$MYIP"
TFVARS
      echo "LAUNCHED: $TYPE in $AZ (saved in infra/terraform.tfvars)"
      exit 0
    fi
  done
done
echo "No capacity in any zone for: ${TYPES:-g6.xlarge g6.2xlarge} (spot=$SPOT). Retry later." >&2
echo "Safety check, instances tagged for this project (expected: nothing):" >&2
aws ec2 describe-instances --filters Name=tag:Project,Values=llm-inference-bench \
  Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].[InstanceId,State.Name,InstanceType]' --output text >&2
exit 1
