# Stepsales Template Pack Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a production-friendly Stepsales template pack to the Dograh stack so the templates can be imported into `workflow_templates` and appear in the UI.

**Architecture:** Keep the current Dograh template delivery path intact by generating workflow-template payloads that match the existing `workflow_templates` shape. Use a structured source file for the 18 Stepsales templates, then produce importable JSON and seed-friendly SQL/output from that source instead of hand-authoring every variant in one monolithic SQL file.

**Tech Stack:** Python 3, JSON, PostgreSQL-compatible SQL seed output, Dograh workflow JSON (`nodes`, `edges`, `viewport`).

---

### Task 1: Map the current template import path

**Files:**
- Read: `scripts/seed-workflow-templates.sql`
- Read: `dograh-src/api/routes/workflow.py`
- Read: `dograh-src/ui/src/app/workflow/create/page.tsx`

- [ ] **Step 1: Confirm where templates are stored**

Expected outcome:
- Templates are stored in `workflow_templates`
- UI reads them from `/api/v1/workflow/templates`

- [ ] **Step 2: Confirm required template schema**

Expected schema:
- `template_name`
- `template_description`
- `template_json`

- [ ] **Step 3: Confirm workflow JSON shape**

Expected shape:
- `nodes`
- `edges`
- `viewport`

### Task 2: Define the source-of-truth template catalog

**Files:**
- Create: `stepsales-templates/stepsales_templates.json`

- [ ] **Step 1: Create catalog structure**

Catalog should include:
- 15 variant templates
- 3 main templates
- metadata for name, description, motion, style, and workflow JSON

- [ ] **Step 2: Normalize shared fields**

Use consistent extraction keys such as:
- `contact_name`
- `company_name`
- `role`
- `hiring_need`
- `timeline`
- `email`
- `next_step`

- [ ] **Step 3: Keep node set constrained**

Use only:
- `globalNode`
- `startCall`
- `agentNode`
- `qa`
- `webhook`
- `endCall`

### Task 3: Create the 15 variant templates

**Files:**
- Modify/Create: `stepsales-templates/stepsales_templates.json`

- [ ] **Step 1: Add 3 Cold Outreach variants**
- [ ] **Step 2: Add 3 Qualification variants**
- [ ] **Step 3: Add 3 Demo Booking variants**
- [ ] **Step 4: Add 3 Follow-up variants**
- [ ] **Step 5: Add 3 Inbound HR Inquiry variants**

Each template must have:
- a distinct `template_name`
- a distinct `template_description`
- a valid workflow JSON body

### Task 4: Create the 3 complete main templates

**Files:**
- Modify/Create: `stepsales-templates/stepsales_templates.json`

- [ ] **Step 1: Add outbound qualification to demo flow**
- [ ] **Step 2: Add outbound qualification to follow-up flow**
- [ ] **Step 3: Add inbound HR conversion flow**

Main templates should be structurally usable end-to-end, not just placeholders.

### Task 5: Build import/export tooling

**Files:**
- Create: `scripts/generate-stepsales-template-seed.py`
- Create: `stepsales-templates/stepsales_templates.sql`

- [ ] **Step 1: Read JSON catalog**
- [ ] **Step 2: Emit idempotent SQL insert statements**
- [ ] **Step 3: Write generated SQL file**

Generated SQL should match the style of `scripts/seed-workflow-templates.sql` and be safe to run repeatedly.

### Task 6: Document how to import the templates

**Files:**
- Create: `stepsales-templates/README.md`

- [ ] **Step 1: Explain source catalog**
- [ ] **Step 2: Explain SQL generation**
- [ ] **Step 3: Explain DB import path**
- [ ] **Step 4: Explain how templates appear in the UI**

### Task 7: Validate output shape

**Files:**
- Validate: `stepsales-templates/stepsales_templates.json`
- Validate: `stepsales-templates/stepsales_templates.sql`

- [ ] **Step 1: Verify all 18 templates exist**
- [ ] **Step 2: Verify every template has required keys**
- [ ] **Step 3: Verify generated SQL is syntactically stable**
- [ ] **Step 4: Verify naming is UI-friendly**

### Task 8: Summarize operational next steps

**Files:**
- Reference: `stepsales-templates/README.md`

- [ ] **Step 1: Provide import command guidance**
- [ ] **Step 2: Call out known limitations**
- [ ] **Step 3: Suggest first-run QA checks**
