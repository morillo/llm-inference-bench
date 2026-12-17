.PHONY: up ip ssh push pull stop start status destroy

# project AWS profile: .env holds `export AWS_PROFILE=<name>` (gitignored, written in Phase 0.3)
-include .env

TF = terraform -chdir=infra
KEY = infra/keys/llm-bench
IP = $(shell $(TF) output -raw public_ip 2>/dev/null)
SSH = ssh -i $(KEY) -o StrictHostKeyChecking=accept-new -o ServerAliveInterval=30 -o ServerAliveCountMax=6 ubuntu@$(IP)

up:            ## create or update the GPU instance
	$(TF) init -upgrade && $(TF) apply

ip:            ## print the instance public IP
	@echo $(IP)

ssh:           ## open a shell on the instance
	$(SSH) -t "cd ~/llm-inference-bench 2>/dev/null; exec bash -l"

push:          ## copy bench/ drills/ scripts/ to the instance
	rsync -az --delete -e "ssh -i $(KEY) -o StrictHostKeyChecking=accept-new" bench drills scripts ubuntu@$(IP):~/llm-inference-bench/

pull:          ## copy results back
	rsync -az -e "ssh -i $(KEY) -o StrictHostKeyChecking=accept-new" ubuntu@$(IP):~/llm-inference-bench/results/raw/ results/raw/

stop:          ## stop the instance (bills only the disk)
	aws ec2 stop-instances --instance-ids $$($(TF) output -raw instance_id)

start:         ## start a stopped instance and refresh its new public IP
	aws ec2 start-instances --instance-ids $$($(TF) output -raw instance_id) >/dev/null
	aws ec2 wait instance-running --instance-ids $$($(TF) output -raw instance_id)
	$(TF) apply -refresh-only -auto-approve >/dev/null && $(TF) output -raw public_ip

status:        ## instance state
	aws ec2 describe-instances --instance-ids $$($(TF) output -raw instance_id) --query 'Reservations[].Instances[].[InstanceId,State.Name,PublicIpAddress]' --output text

destroy:       ## delete the instance and its disk
	$(TF) destroy
