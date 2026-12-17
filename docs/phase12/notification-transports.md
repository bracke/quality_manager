# Optional notification transports

TASK-12D-05 adds `Storage.Inbox.Delivery.Transports.Dispatch` for desktop,
SMTP and HTTPS routes. Use a separate delivery worker after committing
the local notification. A quality operation must never wait for the worker.
A call can wait up to five seconds for its adapter. It holds no coordinator
transaction during that call. Local publication never invokes this API.

## Trust boundary

The installation supplies an independently trusted policy verifier and
a protected absolute path to the channel driver. The verified policy must
pin the deployment, coordinator, occurrence, observation digest, channel,
driver executable and destination. The driver owns endpoint configuration,
credentials, TLS verification and recipient selection. Protect it and its
configuration against replacement by a project or model. Route keys are
opaque ASCII identifiers. Keep secrets out of these keys.

The coordinator checks validated external settings and a nonempty
authority reference. It consults the verifier before claiming and again
immediately before invocation. A denial cannot be overridden by configuration.
No default driver or live recipient is installed.

## Driver contract

The driver receives seven arguments, without a shell or inherited environment.

```text
notify-v1 CHANNEL DESTINATION BINDING OCCURRENCE SEVERITY KIND
```

CHANNEL is DESKTOP, SMTP or HTTPS. BINDING identifies the attempt, deployment,
authority reference and route. OCCURRENCE is the stable notice ID. Raw
observation bytes stay local. The driver must return zero, empty standard
error and exactly one LF-terminated line on standard output.

```text
notify-v1 CHANNEL BINDING delivered
notify-v1 CHANNEL BINDING rejected
```

Return `rejected` only for confirmed non-delivery. A confirmed rejection
or failure to start consumes an attempt. A timeout, nonzero exit, excess
output, cancellation or malformed response leaves an unresolved intent.
Reconcile before retrying. Each output stream is limited to 1,024 bytes.

Tests use an isolated Ada adapter for all channels, including a rejected
handoff, mismatched receipt and revoked authority. They establish the
coordinator contract only. They do not establish live service availability.
