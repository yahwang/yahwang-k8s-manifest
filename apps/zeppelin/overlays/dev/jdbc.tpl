#
# Licensed to the Apache Software Foundation (ASF) under one or more
# contributor license agreements.  See the NOTICE file distributed with
# this work for additional information regarding copyright ownership.
# The ASF licenses this file to You under the Apache License, Version 2.0
# (the "License"); you may not use this file except in compliance with
# the License.  You may obtain a copy of the License at
#
#    http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
kind: Pod
apiVersion: v1
metadata:
  namespace: {{zeppelin.k8s.interpreter.namespace}}
  name: {{zeppelin.k8s.interpreter.pod.name}}
  labels:
    app: {{zeppelin.k8s.interpreter.pod.name}}
    interpreterGroupId: {{zeppelin.k8s.interpreter.group.id}}
    interpreterSettingName: {{zeppelin.k8s.interpreter.setting.name}}
    user: {{ zeppelin.k8s.interpreter.user }}
  {% if zeppelin.k8s.server.uid is defined %}
  ownerReferences:
  - apiVersion: v1
    controller: false
    blockOwnerDeletion: false
    kind: Pod
    name: {{zeppelin.k8s.server.pod.name}}
    uid: {{zeppelin.k8s.server.uid}}
  {% endif %}
spec:
  automountServiceAccountToken: false
  restartPolicy: Never
  {% if zeppelin.k8s.interpreter.setting.name == "onepredict-site" %}
  securityContext: {fsGroup: 1000}
  volumes:
  - name: work
    persistentVolumeClaim: {claimName: onepredict-site-work}
  initContainers:
  - name: onepredict-site
    image: apache/zeppelin:0.12.1
    command: [sh, -ec]
    args:
    - |
      cat > /tmp/requirements.txt <<'EOF'
      annotated-types==0.8.0
      cachetools==6.2.1
      certifi==2026.11.20
      charset-normalizer==3.5.3
      click==8.2.1
      fastavro==1.12.1
      fsspec==2025.10.0
      idna==3.22
      markdown-it-py==4.4.0
      mdurl==0.1.2
      mmh3==5.2.0
      numpy==2.3.5
      pyarrow==18.1.0
      pydantic==2.12.3
      pydantic-core==2.41.4
      pygments==2.21.1
      pyiceberg==0.10.0
      pyiceberg-core==0.6.0
      pyparsing==3.2.5
      pyroaring==1.0.3
      python-dateutil==4.0.0
      requests==2.32.5
      rich==13.9.4
      sortedcontainers==2.4.0
      sqlalchemy==2.1.10
      strictyaml==1.7.3
      tenacity==8.4.2
      typing-extensions==4.16.0
      typing-inspection==0.4.5
      tzdata==2026.6
      urllib3==2.8.1
      zstandard==0.25.0
      EOF
      # Reuse the environment on the volume until the Python version or packages change.
      want="3.12.12 $(sha256sum < /tmp/requirements.txt)"
      if [ "$(cat /work/py312/.ready 2>/dev/null)" = "$want" ]; then exit 0; fi
      cd /tmp
      curl -fsSL --retry 3 https://github.com/astral-sh/uv/releases/download/0.14.0/uv-x86_64-unknown-linux-gnu.tar.gz -o uv.tgz
      echo '5ef099434875a9c9178db4c6d058b829f9b0619aaf9258ee38dec848acc216b9  uv.tgz' | sha256sum -c -
      tar xzf uv.tgz --strip-components=1
      export UV_PYTHON_INSTALL_DIR=/work/python UV_NO_CACHE=1
      ./uv venv --clear --managed-python --python 3.12.12 /work/py312
      ./uv pip install --python /work/py312/bin/python --only-binary :all: -r requirements.txt
      echo "$want" > /work/py312/.ready
    resources:
      requests: {cpu: 100m, memory: 512Mi}
      limits: {cpu: "2", memory: 2Gi}
    volumeMounts: [{name: work, mountPath: /work}]
  {% else %}
  volumes:
  - name: driver
    emptyDir: {}
  initContainers:
  - name: jdbc-driver
    image: apache/zeppelin:0.12.1
    command: [sh, -ec]
    args:
    - |
      cd /driver
      curl -fsSL --retry 3 https://repo.maven.apache.org/maven2/io/trino/trino-jdbc/470/trino-jdbc-470.jar -o trino.jar
      echo '4d46ab71c226a34b78124232e1cab2a00d515fb57c18513b4b6206ce558e2201  trino.jar' | sha256sum -c -
    volumeMounts: [{name: driver, mountPath: /driver}]
  {% endif %}
  containers:
  - name: {{zeppelin.k8s.interpreter.container.name}}
    image: apache/zeppelin:0.12.1
    {% if zeppelin.k8s.interpreter.setting.name == "onepredict-site" %}
    resources:
      requests: {cpu: 100m, memory: 2Gi}
      limits: {cpu: "4", memory: 8Gi}
    volumeMounts:
    - {name: work, mountPath: /work}
    {% else %}
    resources:
      requests: {cpu: 100m, memory: 512Mi}
      limits: {cpu: "1", memory: 1Gi}
    volumeMounts:
    - {name: driver, mountPath: /opt/zeppelin/interpreter/jdbc/trino.jar, subPath: trino.jar}
    {% endif %}
    env:
    - {name: ZEPPELIN_INTP_MEM, value: "-Xmx512m"}
    args:
      - "/opt/zeppelin/bin/interpreter.sh"
      - "-d"
      - "/opt/zeppelin/interpreter/{{zeppelin.k8s.interpreter.group.name}}"
      - "-r"
      - "{{zeppelin.k8s.interpreter.rpc.portRange}}"
      - "-c"
      - "{{zeppelin.k8s.server.rpc.service}}"
      - "-p"
      - "{{zeppelin.k8s.server.rpc.portRange}}"
      - "-i"
      - "{{zeppelin.k8s.interpreter.group.id}}"
      - "-l"
      - "{{zeppelin.k8s.interpreter.localRepo}}/{{zeppelin.k8s.interpreter.setting.name}}"
      - "-g"
      - "{{zeppelin.k8s.interpreter.setting.name}}"
---
kind: Service
apiVersion: v1
metadata:
  namespace: {{zeppelin.k8s.interpreter.namespace}}
  name: {{zeppelin.k8s.interpreter.pod.name}}             # keep Service name the same to Pod name.
  {% if zeppelin.k8s.server.uid is defined %}
  ownerReferences:
  - apiVersion: v1
    controller: false
    blockOwnerDeletion: false
    kind: Pod
    name: {{zeppelin.k8s.server.pod.name}}
    uid: {{zeppelin.k8s.server.uid}}
  {% endif %}
spec:
  clusterIP: None
  ports:
    - name: intp
      port: 12321
    {% if zeppelin.k8s.interpreter.group.name == "spark" %}
    - name: spark-driver
      port: 22321
    - name: spark-blockmanager
      port: 22322
    - name: spark-ui
      port: 4040
    {% endif %}
  selector:
    app: {{zeppelin.k8s.interpreter.pod.name}}
