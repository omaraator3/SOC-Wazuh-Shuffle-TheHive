# Architecture

```text
Windows (attaque) -> VM-VICTIM (agent) -> VM-WAZUH -> Shuffle -> TheHive -> Analyste SOC
```

| VM | Adresse IP | RAM |
| --- | --- | --- |
| VM-WAZUH | 192.168.56.10 | 4 Go |
| VM-SHUFFLE | 192.168.56.20 | 6 Go |
| VM-THEHIVE | 192.168.56.30 | 5 Go |
| VM-VICTIM | 192.168.56.40 | 1 Go |
