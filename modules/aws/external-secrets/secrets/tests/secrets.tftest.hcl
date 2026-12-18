# Plan-only, mocked-provider tests of the rendered manifests.
#
#   cd modules/aws/external-secrets/secrets && tofu init -backend=false && tofu test

mock_provider "kubernetes" {}

run "renders_stores_and_external_secrets" {
  command = plan

  variables {
    cluster_secret_stores = [{ name = "aws-parameter-store", region = "us-east-2" }]
    secret_stores = [
      { name = "app-store", namespace = "app", create_namespace = true, provider_region = "us-east-2" },
      { name = "shared-store", provider_region = "us-west-2", provider_service = "SecretsManager" },
    ]
    external_secrets = [
      {
        name               = "db"
        namespace          = "app"
        secret_store_name  = "app-store"
        secret_target_name = "db-credentials"
        secret_values = [
          { secret_key = "password", remote_ref = { key = "/app/db", property = "password" } },
          { secret_key = "host", remote_ref = { key = "/app/db-host" } },
        ]
      },
      {
        name               = "token"
        secret_store_name  = "aws-parameter-store"
        secret_store_kind  = "ClusterSecretStore"
        secret_target_name = "token"
        refresh_interval   = "5m"
        secret_values      = [{ secret_key = "token", remote_ref = { key = "/token" } }]
      },
    ]
  }

  # ClusterSecretStore
  assert {
    condition     = kubernetes_manifest.cluster_secret_stores[0].manifest.kind == "ClusterSecretStore"
    error_message = "Wrong kind for the cluster secret store."
  }
  assert {
    condition     = kubernetes_manifest.cluster_secret_stores[0].manifest.spec.provider.aws.region == "us-east-2"
    error_message = "ClusterSecretStore region should come from its input."
  }

  # SecretStores
  assert {
    condition     = keys(kubernetes_namespace_v1.this) == ["app"]
    error_message = "Only namespaces with create_namespace = true should be created."
  }
  assert {
    condition     = kubernetes_manifest.secret_stores[0].manifest.metadata.namespace == "app"
    error_message = "SecretStore namespace should pass through."
  }
  assert {
    condition     = kubernetes_manifest.secret_stores[1].manifest.metadata.namespace == "default"
    error_message = "SecretStore namespace should default to 'default'."
  }
  assert {
    condition     = kubernetes_manifest.secret_stores[1].manifest.spec.provider.aws.service == "SecretsManager"
    error_message = "provider_service should be overridable."
  }
  assert {
    condition     = kubernetes_manifest.secret_stores[0].manifest.spec.provider.aws.service == "ParameterStore"
    error_message = "provider_service should default to ParameterStore."
  }

  # ExternalSecrets
  assert {
    condition     = kubernetes_manifest.external_secrets[0].manifest.spec.target.name == "db-credentials"
    error_message = "ExternalSecret target should be secret_target_name."
  }
  assert {
    condition     = kubernetes_manifest.external_secrets[0].manifest.spec.secretStoreRef.kind == "SecretStore" && kubernetes_manifest.external_secrets[0].manifest.spec.refreshInterval == "1h"
    error_message = "secret_store_kind / refresh_interval defaults are wrong."
  }
  assert {
    condition     = kubernetes_manifest.external_secrets[0].manifest.spec.data[0].remoteRef.property == "password"
    error_message = "remote_ref.property should be rendered when set."
  }
  assert {
    condition     = !contains(keys(kubernetes_manifest.external_secrets[0].manifest.spec.data[1].remoteRef), "property")
    error_message = "remote_ref.property should be omitted when unset."
  }
  assert {
    condition     = kubernetes_manifest.external_secrets[1].manifest.spec.secretStoreRef.kind == "ClusterSecretStore" && kubernetes_manifest.external_secrets[1].manifest.spec.refreshInterval == "5m"
    error_message = "secret_store_kind / refresh_interval overrides are wrong."
  }
}
