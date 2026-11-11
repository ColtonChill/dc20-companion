```
[Unit]
Description=DC20 Companion
After=network.target

[Service]
User=dc20
WorkingDirectory=/opt/dc20-companion/app
ExecStart=/usr/local/bin/bun /opt/dc20-companion/app/build/index.js
Restart=on-failure
RestartSec=5
EnvironmentFile=/opt/dc20-companion/app/.env

[Install]
WantedBy=multi-user.target
```
