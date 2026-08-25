resource "aws_s3_bucket" "terragrunt_backend" {
  bucket = "firegoattech-terraform-state"
  object_lock_enabled = true
}

###
# Create the Terraform IAM bootstrap code before uncommenting the following.  The
# code below relies on the Terraform role
###
data "aws_iam_role" "terraform" {
  name = "Terraform"
}

data "aws_iam_policy_document" "allow_terraform_role_admin_access_to_state_bucket" {
  statement {
    actions = ["s3:*"]
    effect = "Allow"
    resources = [
      aws_s3_bucket.terragrunt_backend.arn
    ]
    principals {
      identifiers = [data.aws_iam_role.terraform.arn]
      type = "AWS"
    }
  }
}

resource "aws_s3_bucket_policy" "allow_terraform_write" {
  bucket = aws_s3_bucket.terragrunt_backend.bucket
  policy = data.aws_iam_policy_document.allow_terraform_role_admin_access_to_state_bucket.json
}
