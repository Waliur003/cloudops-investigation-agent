# CloudOps Investigation Agent

An AI agent that investigates AWS incidents with read-only access, explains the
root cause with evidence, and says so when the evidence is not enough.

**Status:** Phase 1 in progress. Infrastructure is written; the agent is next.

## Architecture (Phase 1)

```text
Internet --:80--> ALB (2 public subnets) --:8080 /health--> EC2 t3.micro (web app)
                                                                  |
                                                                  v
                                             CloudWatch Logs /aws/ec2/incident-lab
                                                                  ^
Agent -- assumes --> CloudOpsDiagnosticAgentRole -- read-only ----+--> EC2, ELB, CloudWatch APIs
                                                 -- invoke -------> Bedrock
```

## Deploy

Needs Terraform 1.6+, AWS CLI v2, and an IAM user or SSO role (not root).

```bash
terraform -chdir=terraform/01-workload-sandbox init
terraform -chdir=terraform/01-workload-sandbox apply

terraform -chdir=terraform/02-agent-iam init
terraform -chdir=terraform/02-agent-iam apply
```

## Verify

**1. The app is healthy.** Allow 3 to 5 minutes after the first apply.

```bash
curl -i "$(terraform -chdir=terraform/01-workload-sandbox output -raw alb_url)/health"   # 200 OK
aws logs tail /aws/ec2/incident-lab --since 5m --region us-east-1
```

**2. The agent role can read but not write.** Add this to `~/.aws/config`. Use the
ARN from `terraform -chdir=terraform/02-agent-iam output -raw agent_role_arn`, and
change `default` if you use another profile.

```ini
[profile incident-agent]
role_arn       = <agent_role_arn>
source_profile = default
region         = us-east-1
```

```bash
# Read: works
aws elbv2 describe-target-groups --names incident-lab-tg --profile incident-agent

# Write: must fail with UnauthorizedOperation (--dry-run never changes anything)
SG=$(terraform -chdir=terraform/01-workload-sandbox output -raw ec2_security_group_id)
aws ec2 authorize-security-group-ingress --dry-run --group-id "$SG" \
  --protocol tcp --port 22 --cidr 10.0.0.0/16 --profile incident-agent

# Model: replies
aws bedrock-runtime converse --profile incident-agent \
  --model-id us.amazon.nova-pro-v1:0 \
  --messages '[{"role":"user","content":[{"text":"Reply with OK"}]}]'
```

`DryRunOperation` on the write test would mean the role **can** write. Stop and fix it.

## Tear down after every session

The sandbox costs about $0.05/hour, or about $35/month if left running, mostly for
the ALB and three public IPv4 addresses.

```bash
terraform -chdir=terraform/01-workload-sandbox destroy
```

The `02-agent-iam` role costs nothing and can stay.

## Known trade-offs

These are deliberate for a short-lived lab and would change in production.

| Lab choice | Production choice |
| --- | --- |
| HTTP listener on port 80 | HTTPS with an ACM certificate, HTTP redirect, WAF |
| EC2 in a public subnet, reachable only from the ALB's security group | Private subnets with a NAT Gateway or VPC endpoints |
| One instance | Auto Scaling group across two AZs |
| Local Terraform state | S3 backend with state locking |
| 7-day logs, no VPC Flow Logs | Longer retention, flow logs, KMS keys |
