# Use the default CSP found in govuk_app_config/lib/govuk_app_config/govuk_content_security_policy.rb
GovukContentSecurityPolicy.configure

# Report only mode is controlled in int/stg/prod via the `GOVUK_CSP_REPORT_ONLY` env var
# in the helm charts (see introduction in https://github.com/alphagov/govuk-helm-charts/pull/4862)
# This configures reporting mode for local dev:
Rails.configuration.content_security_policy_report_only = true if Rails.env.development?
