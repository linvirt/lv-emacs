lv-k8s-mode

(deploy "Kubernetes Deployment met recommended labels"
  "apiVersion: apps/v1" n
  "kind: Deployment" n
  "metadata:" n
  "  name: " (p "name: " name) n
  "  namespace: " (p "namespace: " ns "default" noinsert) n
  "  labels:" n
  "    app.kubernetes.io/name: " (s name) n
  "    app.kubernetes.io/instance: " (p "instance: " instance (concat name "-1") noinsert) n
  "    app.kubernetes.io/version: " (p "version: " version "1.0.0" noinsert) n
  "    app.kubernetes.io/component: " (p "component: " component "workload" noinsert) n
  "    app.kubernetes.io/part-of: " (p "part-of: " part-of name noinsert) n
  "    app.kubernetes.io/managed-by: " (p "managed-by: " managed-by "kubectl" noinsert) n
  "spec:" n
  "  replicas: " (p "replicas: " replicas "1" noinsert) n
  "  selector:" n
  "    matchLabels:" n
  "      app.kubernetes.io/name: " (s name) n
  "      app.kubernetes.io/instance: " (s instance) n
  "  template:" n
  "    metadata:" n
  "      labels:" n
  "        app.kubernetes.io/name: " (s name) n
  "        app.kubernetes.io/instance: " (s instance) n
  "        app.kubernetes.io/version: " (s version) n
  "        app.kubernetes.io/component: " (s component) n
  "        app.kubernetes.io/part-of: " (s part-of) n
  "        app.kubernetes.io/managed-by: " (s managed-by) n
  "    spec:" n
  "      containers:" n
  "        - name: " (s name) n
  "          image: " (p "image: " image) ":" (s version) n
  "          ports:" n
  "            - name: http" n
  "              containerPort: " (p "containerPort: " port "8080" noinsert) n)
