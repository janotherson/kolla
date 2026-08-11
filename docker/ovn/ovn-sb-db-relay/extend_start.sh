#!/bin/bash

if [[ ! -r "/var/log/kolla/openvswitch/ovn-sb-relay-${RELAY_ID:-1}.log" ]]; then
    touch /var/log/kolla/openvswitch/ovn-sb-relay-${RELAY_ID:-1}.log
    chown openvswitch:openvswitch /var/log/kolla/openvswitch/ovn-sb-relay-${RELAY_ID:-1}.log
fi
