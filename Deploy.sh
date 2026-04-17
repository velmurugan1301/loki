#!/bin/bash
# ============================================================
# Full Monitoring Stack Deploy / Upgrade Script
# Grafana + Prometheus + Loki + Promtail
# ============================================================
set -e

NAMESPACE="monitoring"
RELEASE="kube-prometheus-stack"
VALUES_FILE="monitoring-values.yaml"

echo "==> Adding Helm repos..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

echo "==> Creating namespace if not exists..."
kubectl create namespace $NAMESPACE --dry-run=client -o yaml | kubectl apply -f -

# -------------------------------------------------------
# IMPORTANT: Delete the loki-loki-stack ConfigMap that
# injects a second Loki datasource with isDefault=true.
# This causes Grafana to crash with "only one datasource
# can be default" error. Safe to delete — Loki still works.
# -------------------------------------------------------
echo "==> Cleaning up conflicting Loki datasource ConfigMap..."
kubectl delete configmap loki-loki-stack -n $NAMESPACE --ignore-not-found

echo "==> Deploying kube-prometheus-stack (Grafana + Prometheus + Loki + Promtail)..."
helm upgrade --install $RELEASE prometheus-community/kube-prometheus-stack \
  -n $NAMESPACE \
  -f $VALUES_FILE

echo "==> Waiting for Grafana pod to be ready..."
kubectl rollout status deployment/${RELEASE}-grafana -n $NAMESPACE --timeout=120s

echo ""
echo "✅ Done! Grafana is running."
echo ""
echo "==> Get admin password:"
echo "    kubectl get secret -n $NAMESPACE ${RELEASE}-grafana -o jsonpath='{.data.admin-password}' | base64 -d; echo"
echo ""
echo "==> Port-forward Grafana:"
echo "    kubectl port-forward svc/${RELEASE}-grafana 3000:80 -n $NAMESPACE"
echo ""
echo "==> Then open: http://localhost:3000  (admin / admin)"
