#!/bin/bash
. ~/post1-run/bench/lib.sh; LOG=setup.log; : > $B/$LOG
$K get ns bench >/dev/null 2>&1 && die "namespace bench already exists"
$K create ns bench >>$LOG 2>&1 || die ns
sed -e 's/namespace: default$/namespace: bench/' -e 's/vms-restore/bench/g' ~/plakar-trial/k8s/rbac.yaml > rbac.yaml
$K apply -f rbac.yaml >>$LOG 2>&1 || die rbac
[ -f id ] || ssh-keygen -q -t ed25519 -N '' -f id -C bench
SC=$($K get pvc spike-it-disk-0 -n default -o jsonpath='{.spec.storageClassName}')
cat > vm.yaml <<Y
apiVersion: kubevirt.io/v1
kind: VirtualMachine
metadata:
  name: bench-1
  namespace: bench
  annotations:
    harvesterhci.io/volumeClaimTemplates: '[{"metadata":{"name":"bench-1-disk-0","annotations":{"harvesterhci.io/imageId":"${IMAGE:?set IMAGE, for example default/image-xxxxx}"}},"spec":{"accessModes":["ReadWriteMany"],"resources":{"requests":{"storage":"10Gi"}},"volumeMode":"Block","storageClassName":"$SC"}}]'
spec:
  runStrategy: RerunOnFailure
  template:
    metadata:
      labels:
        harvesterhci.io/vmName: bench-1
    spec:
      domain:
        machine: {type: q35}
        cpu: {cores: 2, sockets: 1, threads: 1}
        memory: {guest: 4Gi}
        resources:
          requests: {cpu: 200m, memory: 2Gi}
          limits: {cpu: "2", memory: 4Gi}
        devices:
          disks:
            - {name: disk-0, bootOrder: 1, disk: {bus: virtio}}
            - {name: cloudinitdisk, disk: {bus: virtio}}
          interfaces:
            - {name: default, model: virtio, bridge: {}}
      networks:
        - name: default
          multus: {networkName: default/default}
      volumes:
        - name: disk-0
          persistentVolumeClaim: {claimName: bench-1-disk-0}
        - name: cloudinitdisk
          cloudInitNoCloud:
            userData: |
              #cloud-config
              users:
                - name: bench
                  sudo: ALL=(ALL) NOPASSWD:ALL
                  shell: /bin/bash
                  ssh_authorized_keys:
                    - $(cat id.pub)
              runcmd:
                - systemctl enable --now qemu-guest-agent
Y
$K apply -f vm.yaml >>$LOG 2>&1 || die vm
say "vm created"; wait_agent || die "no guest agent"
say "agent up, writing data"
guest 'set -e; head -c 256M /dev/urandom > rand; seq 100000000 | head -c 256M > text; cp rand rand-copy; head -c 256M /dev/urandom > unique; head -c 256M /dev/urandom > inc; sync; df -h / | tail -1; findmnt -no FSTYPE /' 2>&1 | tee -a $LOG
vm_stop || die "vm did not stop"
say SETUPDONE
