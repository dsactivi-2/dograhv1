# Stepsales Template Pack Design

**Goal:** Build a production-friendly Stepsales template pack for Dograh with a maintainable structure: 15 variant templates across 5 core sales motions, plus 3 complete end-to-end main templates that are importable into the current Dograh template system and visible in the UI.

**Context:** The source Stepsales documentation describes a German-speaking B2B telesales agent for selling job listings and booking demos, but also documents several current product gaps: mocked job search, incomplete Stepstone live integration, in-memory CRM/session state, and a heuristic voice path. The template pack must therefore focus on robust conversational sales motions that do not depend on fragile live integrations.

## 1. Objectives

The template pack should:

- fit the current Dograh node system and seeded template mechanism
- be immediately usable from the Dograh UI
- stay consistent in naming, extraction fields, and tool usage
- support German, DACH-oriented B2B telesales
- be extensible later without rewriting the whole set

The template pack should not:

- rely on real-time Stepstone data for core path success
- assume persistent CRM state beyond current tool behavior
- encode highly custom enterprise logic into every template

## 2. Recommended Structure

Instead of creating 25 unrelated templates, the pack will use:

- 5 base motions
- 3 persona/style variants per base motion
- 3 composed main templates

This yields:

- 15 variant templates
- 3 main templates
- total: 18 templates

This is intentionally smaller and more systematic than “5 use cases x 5 separate templates” because it reduces duplication, improves maintainability, and makes QA realistic.

## 3. Base Motions

### 3.1 Cold Outreach

Purpose:
- open cold outbound conversations
- secure permission to continue
- establish relevance fast

Success condition:
- lead agrees to continue to qualification
- or a clear next step is established

### 3.2 Qualification

Purpose:
- understand hiring needs
- capture urgency, role scope, and fit
- identify whether demo or follow-up is the best next step

Success condition:
- lead is qualified and saved
- next step is mutually clear

### 3.3 Demo Booking

Purpose:
- convert active interest into a scheduled meeting
- confirm date/time/email

Success condition:
- demo is booked
- or fallback follow-up is sent

### 3.4 Follow-up / Nurture

Purpose:
- send the right material after interest is shown
- keep momentum without forcing a meeting

Success condition:
- material sent
- callback or future step agreed

### 3.5 Inbound HR Inquiry

Purpose:
- handle inbound interest from HR/recruiting stakeholders
- route intent efficiently
- answer high-level questions and convert to next step

Success condition:
- inquiry resolved, qualified, or converted to meeting/follow-up

## 4. Persona / Style Variants

Each base motion will have 3 variants:

### 4.1 Direct SDR

Characteristics:
- concise
- energetic
- commercially direct
- optimized for pace and throughput

### 4.2 Consultative Advisor

Characteristics:
- more discovery-oriented
- less pushy
- emphasizes understanding before pitching

### 4.3 HR Specialist

Characteristics:
- HR/recruiting vocabulary
- stronger empathy for hiring challenges
- more domain-specific language for recruiting teams

## 5. Variant Template Matrix

The 15 variant templates will be:

### Cold Outreach
- Cold Outreach - Direct SDR
- Cold Outreach - Consultative Advisor
- Cold Outreach - HR Specialist

### Qualification
- Qualification - Direct SDR
- Qualification - Consultative Advisor
- Qualification - HR Specialist

### Demo Booking
- Demo Booking - Direct SDR
- Demo Booking - Consultative Advisor
- Demo Booking - HR Specialist

### Follow-up
- Follow-up - Direct SDR
- Follow-up - Consultative Advisor
- Follow-up - HR Specialist

### Inbound HR Inquiry
- Inbound HR Inquiry - Direct SDR
- Inbound HR Inquiry - Consultative Advisor
- Inbound HR Inquiry - HR Specialist

## 6. Main Templates

The 3 end-to-end templates will be:

### 6.1 Stepsales Main - Outbound Qualification to Demo

Flow:
- cold opener
- qualification
- objection handling
- demo booking
- close

Best for:
- warmer outbound targets
- active recruiting pain
- higher meeting intent

### 6.2 Stepsales Main - Outbound Qualification to Follow-up

Flow:
- cold opener
- qualification
- interest capture
- material send / callback
- CRM handoff
- close

Best for:
- interested but not ready prospects
- leads needing internal discussion
- lower-pressure nurture path

### 6.3 Stepsales Main - Inbound HR Conversion Flow

Flow:
- inbound intent detection
- faq / clarification
- qualification
- demo or follow-up
- CRM handoff
- close

Best for:
- inbound product interest
- HR teams evaluating options
- routing mixed inbound questions

## 7. Node Composition Standard

Templates should stay within the currently verified node set:

- globalNode
- startCall
- agentNode
- qa
- webhook
- endCall

`trigger` and `customNode` are intentionally excluded from the first pack unless a concrete need emerges during implementation.

### Standard Composition

Most templates should use:

- 1 `globalNode`
- 1 `startCall`
- 1 to 3 `agentNode`s
- optional `qa`
- optional `webhook`
- 1 `endCall`

## 8. Shared Extraction Schema

All templates should normalize around the same core fields where relevant:

- `contact_name`
- `company_name`
- `role`
- `hiring_need`
- `roles_hiring_for`
- `urgency`
- `budget_signal`
- `timeline`
- `email`
- `next_step`
- `objection_type`
- `interest_level`

Some templates will only use a subset, but naming should remain consistent across the pack.

## 9. Global Guardrails

Every template should enforce:

- speak German for DACH B2B buyers
- ask one question at a time
- keep answers short and natural for voice
- do not invent live market/job data
- confirm critical details such as email and names
- always drive to a clear next step
- end politely when disinterest is explicit

## 10. Tool Usage Policy

### Allowed tools in the first pack

- `qualify_lead`
- `schedule_demo`
- `send_followup`
- `search_jobs` only where clearly useful and never as the primary dependency

### Tool guidance

- use `qualify_lead` when enough data exists to score/store the lead
- use `schedule_demo` only after email and scheduling intent are confirmed
- use `send_followup` when content delivery is the agreed next step
- use `search_jobs` sparingly because current Stepsales documentation marks this path as partially mocked / not fully production-grade

## 11. UI and Import Strategy

The existing Dograh stack already exposes templates from `workflow_templates` to the UI.

Therefore the implementation should:

- create importable template JSON payloads compatible with the current workflow template structure
- generate a SQL seed or equivalent insertion path that can populate all 18 templates into `workflow_templates`
- preserve template names and descriptions optimized for UI browsing

The result should be:

- templates visible under the current Dograh “From templates” workflow creation path
- templates duplicable into user workflows from the UI/API

## 12. Non-Goals for First Release

The first release should not attempt:

- deep Stepstone live-search dependency
- sophisticated multi-agent orchestration
- advanced enterprise MEDDIC coverage in every template
- custom compliance flows not present in the source system

Those can be layered later once the base pack is stable.

## 13. Implementation Guidance

Implementation should prioritize:

1. one reusable prompt pattern per base motion
2. one consistent field schema across variants
3. one deterministic import path into `workflow_templates`
4. high readability in template names/descriptions inside the UI

The quality bar is not “maximum number of templates.” It is:

- each template has a distinct purpose
- each variant has a distinct conversational style
- each main template is actually usable end-to-end

## 14. Success Criteria

The design is successful if:

- all 18 templates can be imported into Dograh
- all 18 templates show in the UI
- each template has a clear use case and name
- the main templates can be used without further structural editing
- the pack avoids fragile reliance on Stepsales’ currently incomplete live integrations
