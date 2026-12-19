# Dev Environment Bootstrapping - Apply with care!
This Terragrunt unit is meant to be run when the dev environment as one of the first steps.  Running it afterwards can cause serious problems.

Right now this unit creates IAM stuff for Terraform (user/group/role and associated policies). Applying this without care with very likely break
automation somewhere.  The unit also generates a new access key pair and
stores them in SSM so that they can be used in local AWS profiles.

IMPORTANT: This unit also sets up the Terraform backend state bucket, so make sure that running "apply" here does nothing to the state bucket.

## Which AWS profile to use

The `terraform` IAM user has no permissions of its own: its only policy (from the `Terraformers`
group) lets it assume the `Terraform` role, and the role holds the actual permissions. Running with
the `terraform` user's access key directly (e.g. a `default` profile holding that key) fails with
`AccessDenied` on `iam:GetUser`, `iam:GetRole`, etc.

- **Routine runs:** use a profile that assumes the `Terraform` role, e.g.
  ```ini
  [profile terraform@fgt]
  role_arn       = arn:aws:iam::508471420176:role/Terraform
  source_profile = default
  region         = us-east-2
  ```
  and run `AWS_PROFILE=terraform@fgt terragrunt plan`.
- **First-time bootstrap, or fixing a broken `Terraform` role/user/group:** the role may not exist
  or work yet, so use a human IAM user with admin access (e.g. `AWS_PROFILE=jonathan@fgt`) instead.

Check who you are before applying: `aws sts get-caller-identity`.

## State

State is local (`terraform.tfstate` in this directory, gitignored), not in the S3 bucket this unit
manages. Keep a backup of it somewhere safe; it contains the generated access key's secret.


