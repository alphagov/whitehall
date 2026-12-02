# Emergency Banner

The emergency banner is managed by Whitehall, and displayed by Frontend apps.

Whitehall stores emergency banner state in the `govuk-apps-emergency-banner` Kubernetes configMap, which it has read, write, and create permissions for in the EKS Kubernetes cluster. The configMap is mounted on relevant frontend apps as `/etc/emergency-banner/config.yaml`. A process in the kubernetes cluster picks up changes to this configMap and automatically restarts the relevant apps. This means they only have to read the value once, at boot time.

## Initial EKS environment setup

If an entirely new EKS environment is set up (a peer to integration, staging, production), Whitehall must be deployed at least once to that environment *before the frontend apps* so that it can do the initial write of the configMap (this has been done already in integration, staging, and production).

The configMap can't be managed by [govuk-helm-charts] because it would instantly revert any changes made by Whitehall.

## govuk-preview-app

Note that this also works in govuk-preview-app, but the process to watch the configMap and restart the pods is not present there, so the frontend pods will need to be manually rollout-restarted to deploy the banner. In local development, the configMap is created by Kind. In EKS the very first time a previews namespace is created, Whitehall will need to be deployed at least once before any frontend apps can be deployed (this has been done in the integration preview apps)


[govuk-helm-charts]: https://www.github.com/alphagov/govuk-helm-charts
[govuk_web_banner]: https://www.github.com/alphagov/govuk_web_banner