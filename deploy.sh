#!/bin/bash
set -e  # exit on error

ENVIRONMENT="${1:-}"
COMMAND="${2:-deploy}"  # second arg: deploy (default) or destroy

TERRAFORM_OUTPUT_PATH="terra-infra/tf_output.json"
INVENTORY_PATH="ansible/inventory/hosts.ini"
SSH_KEY_PATH="ansible/inventory/id_rsa_${ENVIRONMENT}"
SSH_KEY_NAME="id_rsa_${ENVIRONMENT}"
VENV_PATH=".venv"


if [[ "$ENVIRONMENT" != "dev" && "$ENVIRONMENT" != "prod" ]]; then
  echo "Error: environment must be 'dev' or 'prod'"
  exit 1
fi

echo "Environment selected: $ENVIRONMENT"

export ARM_SUBSCRIPTION_ID="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

# Destroy
if [[ "$COMMAND" == "destroy" ]]; then
  echo -e "\n Destroying infrastructure..."
  cd terra-infra
  terraform init -upgrade
  terraform destroy -auto-approve -var-file ./env/$ENVIRONMENT.tfvars
  rm -rf .terraform .terraform.lock.hcl tf_output.json
  echo -e "\n Infrastructure destroyed!"
  exit 0
fi


# Terraform
echo "Running Terraform Apply..."

cd terra-infra
terraform init
terraform apply -auto-approve -var-file ./env/$ENVIRONMENT.tfvars

terraform output -json > tf_output.json

rm -rf .terraform

cd ..

echo -e "\n Setting up Python virtualenv..."

if [[ ! -d "$VENV_PATH" ]]; then
  python3 -m venv "$VENV_PATH"
  echo "Virtualenv created at $VENV_PATH"
else
  echo "Virtualenv already exists, skipping creation"
fi

"$VENV_PATH/bin/pip" install --quiet --upgrade pip
"$VENV_PATH/bin/pip" install --quiet -r scripts/requirements.txt

echo "Dependencies installed"

echo -e "\n Generating Ansible Inventory & fetching SSH key..."


"$VENV_PATH/bin/python3" scripts/generate_inventory.py \
  --env              "$ENVIRONMENT" \
  --input-json       "$TERRAFORM_OUTPUT_PATH" \
  --output-inventory "$INVENTORY_PATH" \
  --ssh-key-output   "$SSH_KEY_PATH"           

echo -e "\n Sleeping for 15 seconds for Instance Status Check"
sleep 15

echo -e "\n Running Ansible Playbook..."
ansible-playbook ansible/playbook.yml \
  -i    "$INVENTORY_PATH" \
  -l    "$ENVIRONMENT" \
  --private-key "$SSH_KEY_PATH"              

echo -e "\n Cleaning up SSH key..."
rm -f "$SSH_KEY_PATH"                    

echo -e "\n Deployment complete!"