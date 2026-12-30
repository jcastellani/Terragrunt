# Plan-only, mocked-provider tests.
#
#   cd modules/aws/k8s-secrets-from-ssm && tofu init -backend=false && tofu test

mock_provider "kubernetes" {}

mock_provider "aws" {
  mock_data "aws_ssm_parameter" {
    defaults = {
      value = "mock-value"
    }
  }
}

variables {
  namespaces = ["app"]
  secrets = {
    "app-creds" = {
      namespace = "app"
      data = {
        username = "/app/username"
        password = "/app/password"
      }
    }
    "token" = {
      data = { token = "/shared/token" }
    }
  }
}

run "creates_secrets_from_parameters" {
  command = plan

  assert {
    condition     = keys(kubernetes_namespace_v1.this) == ["app"]
    error_message = "Only the listed namespaces should be created."
  }
  assert {
    condition     = toset(keys(data.aws_ssm_parameter.this)) == toset(["app/app-creds/username", "app/app-creds/password", "default/token/token"])
    error_message = "Each (Secret, key) pair should read exactly one parameter."
  }
  assert {
    condition     = data.aws_ssm_parameter.this["app/app-creds/password"].name == "/app/password"
    error_message = "Parameter names should come from the secret's data map."
  }
  assert {
    condition     = alltrue([for p in data.aws_ssm_parameter.this : p.with_decryption])
    error_message = "SecureString parameters must be decrypted."
  }
  assert {
    condition     = kubernetes_secret_v1.this["app-creds"].metadata[0].namespace == "app"
    error_message = "Secret namespace should pass through."
  }
  assert {
    condition     = kubernetes_secret_v1.this["token"].metadata[0].namespace == "default"
    error_message = "Secret namespace should default to 'default'."
  }
  assert {
    condition     = kubernetes_secret_v1.this["token"].type == "Opaque"
    error_message = "Secret type should default to Opaque."
  }
}

run "copies_parameter_values" {
  command = apply

  assert {
    condition     = nonsensitive(kubernetes_secret_v1.this["app-creds"].data) == tomap({ username = "mock-value", password = "mock-value" })
    error_message = "Secret data should hold each parameter's value under its key."
  }
  assert {
    condition     = output.secrets["app/app-creds"].keys == tolist(["password", "username"])
    error_message = "The output should list the keys, sorted."
  }
}
