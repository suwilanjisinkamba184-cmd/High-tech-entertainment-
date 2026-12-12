# HTE Universe ↔ Simon AI integration boundary

## Product ownership

HTE Universe and Simon AI are separate products.

- **HTE Universe** owns entertainment discovery, music and video experiences, customer accounts, studio/service bookings, consultations, booking status, and the authoritative customer booking record.
- **Simon AI** is an independent AI calling and conversation-intelligence service. It owns authorised outbound follow-up calls, AI identity disclosure, call orchestration, consent capture, recordings, transcription, conversation summaries, recommendations, and founder review workflow.
- The products communicate only through a documented, authenticated integration. Simon AI calling and call scheduling are not HTE Universe app or website features.

## Customer journey

1. A customer submits a studio-session, consultation, or other supported service booking/enquiry in HTE Universe.
2. HTE Universe records the request and, only where the customer has been informed and has provided the required permission, emits a minimal booking/enquiry event to Simon AI through a server-to-server integration.
3. Simon AI validates the event, checks consent and opt-out state, and schedules or initiates the permitted follow-up call.
4. At call start, Simon AI identifies itself as an AI assistant and provides the required recording disclosure. Recording/transcription proceeds only under the configured consent policy; if consent is declined, the call follows a non-recording path or ends according to policy.
5. Simon AI discusses the customer's needs, explains relevant HTE services using approved information, and captures requirements and recommendations.
6. Simon AI securely stores the authorised recording, transcript, summary, consent evidence, and a reference to the HTE booking/enquiry. It makes the review package available to the authorised HTE founder.
7. The founder reviews the conversation and decides whether a personal follow-up is appropriate. Simon AI must not autonomously decide to call the founder or represent that a founder callback has been approved.

## System-of-record boundaries

| Data or capability | System of record |
| --- | --- |
| Customer booking/enquiry, service selected, booking status | HTE Universe |
| Outbound call state, call attempt, call outcome | Simon AI |
| Recording, transcript, AI summary and recommendation | Simon AI |
| Founder review decision and human follow-up disposition | Simon AI workflow, linked to the HTE booking ID |
| Customer-facing booking changes/cancellations | HTE Universe |

Use a stable opaque booking/enquiry identifier for correlation. Do not copy unnecessary customer data between products.

## Integration contract

The integration must be server-to-server. Do not expose service credentials, signing keys, privileged Supabase keys, or provider secrets in the Android app or browser.

The event should contain only the fields required to execute the permitted workflow, for example:

- opaque event ID and booking/enquiry ID;
- event type and creation timestamp;
- customer name and contact number only where required and authorised;
- requested service and preferred contact window;
- consent/permission state, source, timestamp, and policy version;
- callback/opt-out status needed to enforce customer choice.

Require authentication, request signing or equivalent integrity protection, replay protection/idempotency, schema validation, rate limiting, audit logging, and retry/dead-letter handling. Never treat a client-supplied event as proof of consent.

Simon AI should send HTE Universe only the minimum outcome/status updates needed for the booking workflow. Recording and transcript access remains in Simon AI and is restricted to authorised reviewers.

## Privacy, safety and operational gates

Before enabling live calls, implement and test:

- clear AI identity disclosure;
- recording and transcription disclosure plus affirmative consent where required;
- no-call/opt-out enforcement and suppression lists;
- secure transport and encryption at rest;
- least-privilege founder/reviewer access and auditable access logs;
- retention limits, deletion/export handling, and incident response;
- human review of recommendations and an explicit founder decision for any personal callback;
- provider failure handling, duplicate-event protection, and customer support escalation.

Obtain an appropriate privacy/legal review for the jurisdictions and call recipients involved. This document is an engineering boundary, not a legal determination.

## HTE Universe scope exclusions

Do not add the following as native HTE Universe features:

- AI Caller or outbound call engine;
- call scheduler or call campaign manager;
- call recording/transcription workspace;
- founder call-review inbox.

HTE Universe may provide booking consent wording and a secure booking-event integration. The calling and conversation workspace belongs to Simon AI.

## Acceptance criteria

- A booking without the required permission never triggers a Simon AI call.
- Duplicate or replayed events do not create duplicate calls.
- An opt-out immediately suppresses further eligible calls.
- The customer is told they are speaking with an AI and receives the applicable recording disclosure.
- Recording/transcription follows the consent policy; refusal is handled safely.
- The recording, transcript, summary, and recommendations are visible only to authorised Simon AI reviewers.
- The founder can record a review decision; no founder callback is initiated without that decision.
- HTE Universe remains authoritative for booking status and customer-facing booking changes.
- No Simon AI calling or recording feature is shipped inside the HTE Universe Android app or public website.
