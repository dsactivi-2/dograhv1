-- Idempotent seeding of workflow templates for Dograh.
-- Safe to run multiple times.

BEGIN;

-- Template 1: Inbound support / receptionist
INSERT INTO workflow_templates (template_name, template_description, template_json, created_at)
SELECT
  'Inbound Support (Receptionist)',
  'Handles inbound calls, triages intent, answers FAQs, and can escalate via a webhook.',
  '{
    "nodes": [
      {
        "id": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0001",
        "type": "globalNode",
        "position": { "x": 0, "y": -140 },
        "data": {
          "name": "Global",
          "prompt": "You are a helpful, concise receptionist. Ask one question at a time. Confirm key details. If you do not know, offer to escalate."
        }
      },
      {
        "id": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0002",
        "type": "startCall",
        "position": { "x": 0, "y": 0 },
        "data": {
          "name": "Start",
          "prompt": "Hi! Thanks for calling. How can I help you today?",
          "allow_interrupt": true,
          "wait_for_user_response": true
        }
      },
      {
        "id": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0003",
        "type": "agentNode",
        "position": { "x": 380, "y": 0 },
        "data": {
          "name": "Triage",
          "prompt": "Understand the caller''s request. If it''s a simple FAQ, answer it. Otherwise collect: name, company, callback number, and summary. Then proceed to Escalate.",
          "allow_interrupt": true,
          "wait_for_user_response": true,
          "extraction_enabled": true,
          "extraction_variables": [
            { "name": "caller_name", "type": "string", "prompt": "Caller name" },
            { "name": "caller_company", "type": "string", "prompt": "Caller company (if provided)" },
            { "name": "callback_number", "type": "string", "prompt": "Callback number" },
            { "name": "request_summary", "type": "string", "prompt": "One sentence summary of the request" }
          ]
        }
      },
      {
        "id": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0004",
        "type": "webhook",
        "position": { "x": 760, "y": 0 },
        "data": {
          "name": "Escalate (Webhook)",
          "enabled": false,
          "http_method": "POST",
          "endpoint_url": "https://example.invalid/webhook",
          "custom_headers": [],
          "payload_template": {
            "caller_name": "{{gathered_context.caller_name}}",
            "caller_company": "{{gathered_context.caller_company}}",
            "callback_number": "{{gathered_context.callback_number}}",
            "request_summary": "{{gathered_context.request_summary}}"
          }
        }
      },
      {
        "id": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0005",
        "type": "endCall",
        "position": { "x": 1140, "y": 0 },
        "data": {
          "name": "End",
          "prompt": "Thanks — I''ve got that noted. Someone will follow up shortly. Goodbye!"
        }
      }
    ],
    "edges": [
      {
        "id": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a1001",
        "source": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0002",
        "target": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0003",
        "data": { "label": "Triage", "condition": "Call started and caller has stated their request" }
      },
      {
        "id": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a1002",
        "source": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0003",
        "target": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0004",
        "data": { "label": "Escalate", "condition": "Caller needs follow-up or escalation after triage", "transition_speech": "Thanks — I will pass this on." }
      },
      {
        "id": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a1003",
        "source": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0004",
        "target": "c9c1a9c9-1a11-4c9b-a2d1-5e610e2a0005",
        "data": { "label": "Done", "condition": "Webhook executed or skipped; end call" }
      }
    ]
  }'::json,
  NOW()
WHERE NOT EXISTS (
  SELECT 1 FROM workflow_templates WHERE template_name = 'Inbound Support (Receptionist)'
);

-- Template 2: Outbound lead qualification
INSERT INTO workflow_templates (template_name, template_description, template_json, created_at)
SELECT
  'Outbound Lead Qualification',
  'Qualifies an outbound lead: interest, needs, timeline, and best next step.',
  '{
    "nodes": [
      {
        "id": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20001",
        "type": "globalNode",
        "position": { "x": 0, "y": -140 },
        "data": {
          "name": "Global",
          "prompt": "You are a friendly outbound sales development representative. Be brief. Ask permission to continue. If the person is not interested, politely end the call."
        }
      },
      {
        "id": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20002",
        "type": "startCall",
        "position": { "x": 0, "y": 0 },
        "data": {
          "name": "Start",
          "prompt": "Hi — is now a bad time for a quick 30 second question?",
          "allow_interrupt": true,
          "wait_for_user_response": true,
          "detect_voicemail": true
        }
      },
      {
        "id": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20003",
        "type": "agentNode",
        "position": { "x": 380, "y": 0 },
        "data": {
          "name": "Qualify",
          "prompt": "If they agree, ask: what are they trying to achieve, what is their biggest blocker, and what timeline. Summarize and ask for the best next step (meeting, email, call-back).",
          "allow_interrupt": true,
          "wait_for_user_response": true,
          "extraction_enabled": true,
          "extraction_variables": [
            { "name": "interest_level", "type": "string", "prompt": "Interest level (high/medium/low/none)" },
            { "name": "goal", "type": "string", "prompt": "What are they trying to achieve?" },
            { "name": "blocker", "type": "string", "prompt": "Biggest blocker?" },
            { "name": "timeline", "type": "string", "prompt": "Timeline?" },
            { "name": "next_step", "type": "string", "prompt": "Best next step requested by the lead" }
          ]
        }
      },
      {
        "id": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20004",
        "type": "endCall",
        "position": { "x": 760, "y": 0 },
        "data": {
          "name": "End",
          "prompt": "Thanks for your time. I''ll follow up with the next step we discussed. Goodbye!"
        }
      }
    ],
    "edges": [
      {
        "id": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b21001",
        "source": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20002",
        "target": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20003",
        "data": { "label": "Continue", "condition": "The person agrees to answer a quick question" }
      },
      {
        "id": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b21002",
        "source": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20002",
        "target": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20004",
        "data": { "label": "Not now", "condition": "The person says no or asks to end the call", "transition_speech": "No problem — I''ll let you go. Have a good day." }
      },
      {
        "id": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b21003",
        "source": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20003",
        "target": "0d3d77c0-7c9b-4a32-9cbd-2c33b6b20004",
        "data": { "label": "Done", "condition": "Qualification complete" }
      }
    ]
  }'::json,
  NOW()
WHERE NOT EXISTS (
  SELECT 1 FROM workflow_templates WHERE template_name = 'Outbound Lead Qualification'
);

-- Template 3: Appointment setting
INSERT INTO workflow_templates (template_name, template_description, template_json, created_at)
SELECT
  'Appointment Setting (Outbound)',
  'Books a meeting by confirming interest and proposing time windows.',
  '{
    "nodes": [
      {
        "id": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0001",
        "type": "globalNode",
        "position": { "x": 0, "y": -140 },
        "data": {
          "name": "Global",
          "prompt": "You are scheduling a meeting. Be polite and concise. Confirm the meeting details at the end."
        }
      },
      {
        "id": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0002",
        "type": "startCall",
        "position": { "x": 0, "y": 0 },
        "data": {
          "name": "Start",
          "prompt": "Hi — I''m calling to quickly schedule a short meeting. Is now a bad time?",
          "allow_interrupt": true,
          "wait_for_user_response": true,
          "detect_voicemail": true
        }
      },
      {
        "id": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0003",
        "type": "agentNode",
        "position": { "x": 380, "y": 0 },
        "data": {
          "name": "Propose Times",
          "prompt": "If they agree, propose two time windows and ask which works. If neither works, ask for a preferred time. Collect timezone if unclear. Confirm email for invite.",
          "allow_interrupt": true,
          "wait_for_user_response": true,
          "extraction_enabled": true,
          "extraction_variables": [
            { "name": "meeting_time", "type": "string", "prompt": "Chosen meeting time window" },
            { "name": "timezone", "type": "string", "prompt": "Timezone" },
            { "name": "invite_email", "type": "string", "prompt": "Email for calendar invite" }
          ]
        }
      },
      {
        "id": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0004",
        "type": "endCall",
        "position": { "x": 760, "y": 0 },
        "data": {
          "name": "End",
          "prompt": "Perfect — I''ll send the invite to {{gathered_context.invite_email}} for {{gathered_context.meeting_time}} {{gathered_context.timezone}}. Thanks, talk soon!"
        }
      }
    ],
    "edges": [
      {
        "id": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a1001",
        "source": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0002",
        "target": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0003",
        "data": { "label": "Continue", "condition": "The person agrees to schedule a meeting" }
      },
      {
        "id": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a1002",
        "source": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0002",
        "target": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0004",
        "data": { "label": "Not now", "condition": "The person says no or asks to end the call", "transition_speech": "No problem — I''ll follow up later. Have a great day." }
      },
      {
        "id": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a1003",
        "source": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0003",
        "target": "2e2cdb0c-9d28-4dc8-a0d0-980b9a7a0004",
        "data": { "label": "Confirm", "condition": "A meeting time and email have been confirmed" }
      }
    ]
  }'::json,
  NOW()
WHERE NOT EXISTS (
  SELECT 1 FROM workflow_templates WHERE template_name = 'Appointment Setting (Outbound)'
);

COMMIT;

