# Dev Environment Bootstrapping - Apply with care!
This Terragrunt unit is meant to be run when the dev environment as one of the first steps.  Running it afterwards can cause serious problems.

Right now this unit creates IAM stuff for Terraform (user/group/role and associated policies). Applying this without care with very likely break
automation somewhere.  The unit also generates a new access key pair and
stores them in SSM so that they can be used in local AWS profiles.

IMPORTANT: This unit also sets up the Terraform backend state bucket, so make sure that running "apply" here does nothing to the state bucket.


