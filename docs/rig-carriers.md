# The team rig behind a web server

[Back to the README](../README.md)

Audience: the person who runs the host of a team rig, and the owner who sets up a rig client.

A rig client reaches its team rig over one of four carriers, named by the scheme of `MDAT_RIG_URL`. All four carry the same frames and the same key proof.

| URL | Carrier | What runs on the rig host |
|---|---|---|
| `ssh://[user@]host[:port]` | SSH on standard input and output | the SSH account’s forced command, `DistroAgentsTools.fn.sh --intern-rig-gateway --stdio --rig-name <name>` |
| `local://<place name>` | a rig workspace on the same computer, found by its place name | nothing to start: the client’s carrier starts the gateway of that workspace with the tooling installed in it (`AgentsRigLocalCarrier.sh`) |
| `wss://host[:port]/path` (`ws://` on the loopback only) | WebSocket | `DistroAgentsTools.fn.sh --intern-rig-websocket --listen 127.0.0.1:<port> --rig-name <name> [--path /rig/link] [--allow-origin <origin>]...` |
| `https://host[:port]/path` (`http://` on the loopback only) | POST of frames and a long poll | `DistroAgentsTools.fn.sh --intern-rig-https --listen 127.0.0.1:<port> --rig-name <name> [--path /rig/exchange]` |

The rig name is the host of the URL, or the place name of a `local://` URL. It is what the client’s key proof signs, so the service and the URL must agree.

A `local://` URL names a place of the client’s own registry (the installer registers the places of a computer). The place must be a workspace with its tooling installed in its `.local`. The rig’s own tooling finds its team data, and the client’s environment does not reach it. The key proof is the same as over any carrier: a key of the client must be registered in that rig by the human-owner.

## The class of a carrier

The rig treats every carrier alike after the key proof: no right depends on the carrier. A person still reads which carrier a link uses, so the tooling labels it.

| Class | URLs | Shown |
| --- | --- | --- |
| `encrypted` | `https://`, `wss://`, `ssh://` | nothing |
| `local` | `local://<place name>` | nothing |
| `clear-text` | `http://` and `ws://` on the loopback, which is how a forwarded port looks | a warning in `--rig-link status` and in `--config-check` |

Clear text off the loopback is refused. On the loopback it is safe only where the forwarded port is itself encrypted, as an ssh forward is. `AgentsRigCarrierClassCheck` also guards that the class is read by those two places and by no code that decides a right.

## What the services do and do not decide

The two services listen on the loopback (the WebSocket service also on a unix socket) and never on a public address. They do not end TLS and decide nothing about who the caller is: the proof is in the frames, and a connection that is not `ready` within 60 seconds is ended. Put a web server in front for TLS and for the public address.

## A reverse proxy in front

Pass the path to the loopback port and keep these:

- **WebSocket.** The upgrade must pass: `proxy_http_version 1.1`, `proxy_set_header Upgrade $http_upgrade`, `proxy_set_header Connection "upgrade"`. The idle timeout of the proxy must be above 120 seconds, since the service ends a link that is silent for that long and each end pings every 25 to 30 seconds. Do not buffer.
- **HTTPS.** A poll waits up to 25 seconds, so the read timeout of the proxy must be above 30 seconds. Turn request and response buffering off, and allow bodies of 16 MiB.
- A browser sends an `Origin` header and a client of ours sends none. The WebSocket service refuses a request that has one (403) unless `--allow-origin` names it, so only the web pages you name can open a link.

An example for nginx, with the service on port 8765:

	location /rig/link {
		proxy_pass http://127.0.0.1:8765;
		proxy_http_version 1.1;
		proxy_set_header Upgrade $http_upgrade;
		proxy_set_header Connection "upgrade";
		proxy_read_timeout 300s;
		proxy_buffering off;
	}

## The Hub

The Hub is the page of a rig for people. Its service is one more on the loopback, and it is no carrier of a rig client:

	DistroAgentsTools.fn.sh --intern-rig-portal --listen 127.0.0.1:<port> --rig-name <name> --allow-origin <origin> [--path /rig/portal] [--static-root <folder>]

- It answers a WebSocket at `--path`, and with `--static-root` it gives the files of the page. A page of another origin than `--allow-origin` is refused with 403.
- A person signs in with the key of the browser, a passkey, a code sent by e-mail, or a provider that speaks OpenID Connect. The exchange with the provider runs in this service, and no secret of it reaches the browser. Each provider is a file `<name>.conf` in `.local/agents/rig-portal/providers`, with the lines `issuer: `, `client-id: `, `client-secret: ` and `return-url: `. The provider must accept that return address, `https://<host><path>/sign-in-return`.
- The proxy rules above hold for it: the upgrade must pass, and nothing is buffered. The browser must reach it by `https://`, since its cookies are for a secure connection only.
- While the team services of the host are disabled, the Hub still answers, and it says so on its dashboard.
- On a machine of `setup.machine-mdci`, the install step `muws` sets up the service and nginx in front of it. The documents of that package, `docs/hub-setup.md` and `docs/hub.md`, say how a host is set up and what people do in the Hub.
- Planned: the service moves to `setup.machine-mdci`, so that a rig with no agents has a Hub too.

## What is not checked

A real web server and TLS in front of either service have not been run. The checks (`AgentsRigWebSocketCheck`, `AgentsRigHttpsCheck`) drive the services on the loopback.
