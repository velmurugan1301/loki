#!/bin/bash
# ============================================================
# Fix "Datasource ${DS_LOKI} was not found" in Grafana
# Run this AFTER the stack is deployed and Grafana is Running
# ============================================================
set -e

NAMESPACE="monitoring"
RELEASE="kube-prometheus-stack"

echo "==> Getting Grafana admin password..."
PASS=$(kubectl get secret -n $NAMESPACE ${RELEASE}-grafana \
  -o jsonpath="{.data.admin-password}" | base64 -d)
echo "    Password: $PASS"

echo "==> Getting Grafana pod name..."
POD=$(kubectl get pod -n $NAMESPACE -l app.kubernetes.io/name=grafana \
  -o jsonpath='{.items[0].metadata.name}')
echo "    Pod: $POD"

echo "==> Verifying Loki datasource has uid=DS_LOKI..."
kubectl exec -n $NAMESPACE $POD -c grafana -- \
  wget -qO- "http://admin:${PASS}@localhost:3000/api/datasources" 2>/dev/null \
  | python3 -c "
import json, sys
ds = json.load(sys.stdin)
for d in ds:
    print(f\"  name={d['name']}  uid={d['uid']}  isDefault={d['isDefault']}\")
"

echo ""
echo "==> Listing all dashboards..."
kubectl exec -n $NAMESPACE $POD -c grafana -- \
  wget -qO- "http://admin:${PASS}@localhost:3000/api/search?type=dash-db" 2>/dev/null \
  | python3 -c "
import json, sys
boards = json.load(sys.stdin)
for b in boards:
    print(f\"  uid={b['uid']}  title={b['title']}\")
"

echo ""
echo "==> To fix a specific dashboard, run:"
echo "    DASH_UID=<uid from above>"
echo ""
echo "    kubectl exec -n $NAMESPACE $POD -c grafana -- \\"
echo "      wget -qO- \"http://admin:\${PASS}@localhost:3000/api/dashboards/uid/\${DASH_UID}\" 2>/dev/null \\"
echo "      | python3 -c \""
echo "import json,sys; d=json.load(sys.stdin)"
echo "raw=json.dumps(d)"
echo "fixed=raw.replace('\\\${DS_LOKI}','DS_LOKI')"
echo "print(fixed)"
echo "\" > /tmp/fixed-dashboard.json"
echo ""
echo "    Then re-import /tmp/fixed-dashboard.json via Grafana UI:"
echo "    Dashboards → Import → Upload JSON file"
