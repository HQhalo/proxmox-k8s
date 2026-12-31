helm repo add traefik https://traefik.github.io/charts
helm repo update
heml upgrade --install traefik traefik/traefik \
  --namespace kube-system \
  --create-namespace \
  -f values.yaml