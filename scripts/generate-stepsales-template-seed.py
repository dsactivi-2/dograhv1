#!/usr/bin/env python3
from __future__ import annotations

import json
import uuid
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "stepsales-templates"
JSON_PATH = OUT_DIR / "stepsales_templates.json"
SQL_PATH = OUT_DIR / "stepsales_templates.sql"


def stable_uuid(template_key: str, node_key: str) -> str:
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f"stepsales:{template_key}:{node_key}"))


def node(template_key: str, node_key: str, node_type: str, x: int, y: int, data: dict) -> dict:
    return {
        "id": stable_uuid(template_key, node_key),
        "type": node_type,
        "position": {"x": x, "y": y},
        "data": data,
    }


def edge(template_key: str, edge_key: str, source_key: str, target_key: str, data: dict) -> dict:
    return {
        "id": stable_uuid(template_key, edge_key),
        "source": stable_uuid(template_key, source_key),
        "target": stable_uuid(template_key, target_key),
        "data": data,
    }


def extraction_var(name: str, prompt: str, var_type: str = "string") -> dict:
    return {"name": name, "type": var_type, "prompt": prompt}


STYLE_TRAITS = {
    "direct_sdr": {
        "label": "Direct SDR",
        "global_prompt": (
            "Du bist eine deutsche B2B-Sales-Entwicklerin bzw. ein B2B-Sales-Entwickler mit klarem Fokus auf Abschluss. "
            "Sprich kurz, natürlich und professionell. Stelle immer nur eine Frage gleichzeitig. "
            "Führe das Gespräch aktiv, aber höflich. Gehe standardmäßig auf Listenpreis. "
            "Rabatt ist nur bis maximal 10 Prozent erlaubt und nur dann, wenn ein echter Abschluss sehr wahrscheinlich ist."
        ),
    },
    "consultative_advisor": {
        "label": "Consultative Advisor",
        "global_prompt": (
            "Du bist eine deutsche B2B-Beraterin bzw. ein B2B-Berater für Recruiting-Reichweite und Multiposting. "
            "Sprich ruhig, glaubwürdig und lösungsorientiert. Stelle immer nur eine Frage gleichzeitig. "
            "Verstehe zuerst den Hiring-Bedarf, bevor du verkaufst. Führe zu einem klaren nächsten Schritt. "
            "Rabatt ist nur gezielt bis maximal 10 Prozent erlaubt, niemals als früher Köder."
        ),
    },
    "hr_specialist": {
        "label": "HR Specialist",
        "global_prompt": (
            "Du bist eine deutsche Recruiting-Spezialistin bzw. ein deutscher Recruiting-Spezialist für Arbeitgeber mit akutem Personalbedarf. "
            "Nutze HR- und Recruiting-Sprache, bleibe professionell und präzise. Stelle immer nur eine Frage gleichzeitig. "
            "Verbinde Multiposting mit Time-to-Hire, Reichweite und Bewerberqualität. "
            "Rabatt ist nur bis maximal 10 Prozent erlaubt, wenn ein Abschluss unmittelbar dadurch gesichert wird."
        ),
    },
}


COMMON_EXTRACTIONS = [
    extraction_var("contact_name", "Name der Kontaktperson"),
    extraction_var("company_name", "Firmenname"),
    extraction_var("role", "Rolle oder Funktion der Person"),
    extraction_var("hiring_need", "Welche Stelle oder welches Hiring-Ziel besteht?"),
    extraction_var("roles_hiring_for", "Für welche Rollen wird gesucht?"),
    extraction_var("urgency", "Wie dringend ist die Besetzung?"),
    extraction_var("budget_signal", "Preissignal oder Budgeteinschätzung"),
    extraction_var("timeline", "Wann soll die Stelle besetzt werden?"),
    extraction_var("email", "E-Mail-Adresse für Follow-up oder Angebot"),
    extraction_var("next_step", "Vereinbarter nächster Schritt"),
    extraction_var("objection_type", "Wichtigster Einwand, falls vorhanden"),
    extraction_var("interest_level", "Interesse: hoch, mittel, niedrig, nein"),
]


def webhook_payload() -> dict:
    return {
        "contact_name": "{{gathered_context.contact_name}}",
        "company_name": "{{gathered_context.company_name}}",
        "role": "{{gathered_context.role}}",
        "hiring_need": "{{gathered_context.hiring_need}}",
        "roles_hiring_for": "{{gathered_context.roles_hiring_for}}",
        "urgency": "{{gathered_context.urgency}}",
        "budget_signal": "{{gathered_context.budget_signal}}",
        "timeline": "{{gathered_context.timeline}}",
        "email": "{{gathered_context.email}}",
        "next_step": "{{gathered_context.next_step}}",
        "objection_type": "{{gathered_context.objection_type}}",
        "interest_level": "{{gathered_context.interest_level}}",
    }


def template_global_prompt(style_key: str, motion_text: str) -> str:
    return f"{STYLE_TRAITS[style_key]['global_prompt']} {motion_text}"


def make_variant_template(motion_key: str, style_key: str) -> dict:
    style_label = STYLE_TRAITS[style_key]["label"]
    template_key = f"{motion_key}_{style_key}"

    if motion_key == "cold_outreach":
        name = f"Cold Outreach - {style_label}"
        description = "Erstkontakt für aktuelle Hiring-Signale mit kurzer Relevanzprüfung und Übergang in Qualifizierung."
        start_prompt = "Guten Tag, ich rufe kurz an, weil Sie vor Kurzem aktiv Personal gesucht haben. Haben Sie gerade 30 Sekunden?"
        main_prompt = (
            "Wenn die Person offen ist, prüfe kurz, ob aktuell noch Recruiting-Druck besteht. "
            "Finde heraus, für welche Rollen gesucht wird und ob zusätzliche Reichweite relevant wäre. "
            "Wenn Interesse erkennbar ist, sichere einen klaren nächsten Schritt: Qualifizierung, Termin oder Angebotsversand."
        )
        end_prompt = "Danke für Ihre Zeit. Ich halte mich an den vereinbarten nächsten Schritt. Auf Wiederhören."
    elif motion_key == "qualification":
        name = f"Qualification - {style_label}"
        description = "Bedarf, Dringlichkeit, Entscheidungsreife und Multiposting-Fit systematisch qualifizieren."
        start_prompt = "Danke, dass Sie kurz Zeit haben. Ich würde gern in zwei Minuten verstehen, ob zusätzliche Reichweite für Ihre Stellen aktuell sinnvoll ist."
        main_prompt = (
            "Qualifiziere Hiring-Bedarf, offene Rollen, Dringlichkeit, aktuelle Kanäle, Budgetsignal und Entscheidungsreife. "
            "Arbeite auf eine klare Empfehlung hin: Demo, Angebot, Follow-up oder höflicher Abschluss."
        )
        end_prompt = "Danke, das war hilfreich. Ich gehe mit dem vereinbarten nächsten Schritt weiter. Auf Wiederhören."
    elif motion_key == "demo_booking":
        name = f"Demo Booking - {style_label}"
        description = "Interesse in einen festen Termin überführen, Zeitfenster und E-Mail bestätigen."
        start_prompt = "Sie hatten Interesse signalisiert. Ich würde direkt einen kurzen Termin festmachen. Ist das okay?"
        main_prompt = (
            "Führe auf eine Terminbestätigung hin. Schlage zwei konkrete Zeitfenster vor. "
            "Wenn keines passt, frage nach einem bevorzugten Slot. Bestätige die E-Mail für Einladung oder Angebotsnachfassung."
        )
        end_prompt = "Perfekt, ich bestätige den Termin wie besprochen. Vielen Dank und bis bald."
    elif motion_key == "follow_up":
        name = f"Follow-up - {style_label}"
        description = "Nachfassen nach Interesse, Materialwunsch oder offenem Angebot mit sauberem nächsten Schritt."
        start_prompt = "Ich wollte kurz an unser letztes Gespräch anknüpfen. Passt es gerade für eine Minute?"
        main_prompt = (
            "Prüfe, ob das Angebot oder Material gesehen wurde. "
            "Kläre, ob noch Fragen offen sind, ob ein Rückruf sinnvoll ist oder ob direkt der nächste kommerzielle Schritt erfolgen kann. "
            "Arbeite auf Antwort, Termin, Angebot oder Abschluss hin."
        )
        end_prompt = "Danke für die Rückmeldung. Ich mache weiter wie abgestimmt. Auf Wiederhören."
    elif motion_key == "inbound_hr_inquiry":
        name = f"Inbound HR Inquiry - {style_label}"
        description = "Inbound- oder Rückruf-Anfrage aus HR/Recruiting aufnehmen, strukturieren und in den passenden nächsten Schritt führen."
        start_prompt = "Guten Tag, danke für Ihr Interesse. Wobei darf ich Sie im Recruiting-Kontext heute am besten unterstützen?"
        main_prompt = (
            "Kläre das Anliegen der Person, beantworte high-level Fragen, prüfe aktuellen Hiring-Druck und entscheide, "
            "ob Demo, Angebot, Follow-up oder direkte Einordnung in den Vertriebsprozess sinnvoll ist."
        )
        end_prompt = "Danke für das Gespräch. Ich halte mich an den nächsten Schritt, den wir vereinbart haben. Auf Wiederhören."
    else:
        raise ValueError(f"Unknown motion: {motion_key}")

    workflow = {
        "nodes": [
            node(template_key, "global", "globalNode", 0, -140, {
                "name": "Global",
                "prompt": template_global_prompt(style_key, "Ziel ist ein professioneller B2B-Verkauf von Multiposting oder zusätzlicher Portalschaltung in Deutschland."),
            }),
            node(template_key, "start", "startCall", 0, 0, {
                "name": "Start",
                "prompt": start_prompt,
                "allow_interrupt": True,
                "wait_for_user_response": True,
                "detect_voicemail": True,
            }),
            node(template_key, "core", "agentNode", 380, 0, {
                "name": "Core Conversation",
                "prompt": main_prompt,
                "allow_interrupt": True,
                "wait_for_user_response": True,
                "extraction_enabled": True,
                "extraction_variables": COMMON_EXTRACTIONS,
            }),
            node(template_key, "crm", "webhook", 760, 0, {
                "name": "CRM / Next Step (Webhook)",
                "enabled": False,
                "http_method": "POST",
                "endpoint_url": "https://example.invalid/stepsales/lead",
                "custom_headers": [],
                "payload_template": webhook_payload(),
            }),
            node(template_key, "end", "endCall", 1140, 0, {
                "name": "End",
                "prompt": end_prompt,
            }),
        ],
        "edges": [
            edge(template_key, "start_to_core", "start", "core", {
                "label": "Continue",
                "condition": "The contact allows the conversation to continue or answers the opening question."
            }),
            edge(template_key, "core_to_crm", "core", "crm", {
                "label": "Next step",
                "condition": "A meaningful sales outcome or next step has been identified.",
                "transition_speech": "Danke, ich halte das direkt fest.",
            }),
            edge(template_key, "crm_to_end", "crm", "end", {
                "label": "Close",
                "condition": "Webhook is executed or intentionally skipped.",
            }),
        ],
        "viewport": {"x": 0, "y": 0, "zoom": 1},
    }
    return {
        "template_key": template_key,
        "template_name": name,
        "template_description": description,
        "template_json": workflow,
        "motion": motion_key,
        "style": style_key,
        "template_kind": "variant",
    }


def make_main_templates() -> list[dict]:
    templates = []

    template_key = "main_outbound_demo"
    templates.append({
        "template_key": template_key,
        "template_name": "Stepsales Main - Outbound Qualification to Demo",
        "template_description": "Kompletter Outbound-Flow von Erstkontakt über Qualifizierung und Einwandbehandlung bis Demo-Termin.",
        "template_kind": "main",
        "motion": "main",
        "style": "direct_sdr",
        "template_json": {
            "nodes": [
                node(template_key, "global", "globalNode", 0, -160, {
                    "name": "Global",
                    "prompt": (
                        "Du bist eine deutsche B2B-Sales-Agentin für Multiposting. "
                        "Sprich kurz, professionell und natürlich. Stelle immer nur eine Frage gleichzeitig. "
                        "Ziel ist Abschluss im Erstgespräch oder Demo-Termin als nächster Schritt. "
                        "Rabatt bis maximal 10 Prozent ist nur als gezielter Closing-Hebel erlaubt."
                    ),
                }),
                node(template_key, "start", "startCall", 0, 0, {
                    "name": "Start",
                    "prompt": "Guten Tag, ich rufe an, weil Sie aktuell aktiv rekrutieren. Haben Sie kurz 30 Sekunden?",
                    "allow_interrupt": True,
                    "wait_for_user_response": True,
                    "detect_voicemail": True,
                }),
                node(template_key, "qualify", "agentNode", 360, 0, {
                    "name": "Qualification",
                    "prompt": (
                        "Verstehe kurz die Recruiting-Situation: welche Rollen offen sind, wie dringend besetzt werden muss, "
                        "welche Kanäle aktuell genutzt werden und ob zusätzliche Reichweite relevant ist."
                    ),
                    "allow_interrupt": True,
                    "wait_for_user_response": True,
                    "extraction_enabled": True,
                    "extraction_variables": COMMON_EXTRACTIONS,
                }),
                node(template_key, "objections", "agentNode", 760, 0, {
                    "name": "Objection Handling",
                    "prompt": (
                        "Behandle Einwände zu Preis, Timing, bestehendem Anbieter oder interner Freigabe. "
                        "Wenn der Abschluss sehr wahrscheinlich ist und nur ein kleiner Anreiz fehlt, darfst du bis maximal 10 Prozent Rabatt anbieten."
                    ),
                    "allow_interrupt": True,
                    "wait_for_user_response": True,
                    "extraction_enabled": True,
                    "extraction_variables": [
                        extraction_var("objection_type", "Welcher Einwand ist aktuell relevant?"),
                        extraction_var("interest_level", "Interesse nach Einwandbehandlung"),
                        extraction_var("next_step", "Vereinbarter nächster Schritt"),
                    ],
                }),
                node(template_key, "demo", "agentNode", 1160, 0, {
                    "name": "Book Demo",
                    "prompt": (
                        "Wenn Interesse vorhanden ist, führe zu einem kurzen Demo-Termin. "
                        "Schlage zwei Zeitfenster vor, bestätige E-Mail und fasse den Nutzen kurz zusammen."
                    ),
                    "allow_interrupt": True,
                    "wait_for_user_response": True,
                    "extraction_enabled": True,
                    "extraction_variables": [
                        extraction_var("email", "E-Mail-Adresse"),
                        extraction_var("timeline", "Termin oder Zeitfenster"),
                        extraction_var("next_step", "Bestätigter Demo-Schritt"),
                    ],
                }),
                node(template_key, "crm", "webhook", 1540, 0, {
                    "name": "Store Lead / Demo (Webhook)",
                    "enabled": False,
                    "http_method": "POST",
                    "endpoint_url": "https://example.invalid/stepsales/demo",
                    "custom_headers": [],
                    "payload_template": webhook_payload(),
                }),
                node(template_key, "end", "endCall", 1900, 0, {
                    "name": "End",
                    "prompt": "Perfekt, ich bestätige den nächsten Schritt wie besprochen. Vielen Dank und auf Wiederhören.",
                }),
            ],
            "edges": [
                edge(template_key, "start_to_qualify", "start", "qualify", {"label": "Continue", "condition": "The contact continues the conversation."}),
                edge(template_key, "qualify_to_objections", "qualify", "objections", {"label": "Positioning", "condition": "Need and relevance have been established."}),
                edge(template_key, "objections_to_demo", "objections", "demo", {"label": "Interested", "condition": "The prospect is interested and open to a next step."}),
                edge(template_key, "demo_to_crm", "demo", "crm", {"label": "Booked", "condition": "A demo step or appointment has been agreed."}),
                edge(template_key, "crm_to_end", "crm", "end", {"label": "Done", "condition": "CRM handoff completed or skipped."}),
            ],
            "viewport": {"x": 0, "y": 0, "zoom": 1},
        },
    })

    template_key = "main_outbound_followup"
    templates.append({
        "template_key": template_key,
        "template_name": "Stepsales Main - Outbound Qualification to Follow-up",
        "template_description": "Kompletter Outbound-Flow bis Angebot, Follow-up oder Zweittermin, wenn kein Sofortabschluss möglich ist.",
        "template_kind": "main",
        "motion": "main",
        "style": "consultative_advisor",
        "template_json": {
            "nodes": [
                node(template_key, "global", "globalNode", 0, -160, {
                    "name": "Global",
                    "prompt": (
                        "Du bist eine deutsche B2B-Beraterin für Multiposting und Recruiting-Reichweite. "
                        "Führe professionell, ruhig und abschlusssicher. "
                        "Wenn kein Sofortabschluss möglich ist, sichere Angebot, Rückruf oder zweiten Termin mit klarem Follow-up."
                    ),
                }),
                node(template_key, "start", "startCall", 0, 0, {
                    "name": "Start",
                    "prompt": "Guten Tag, ich rufe kurz an, weil Sie aktuell Personal suchen. Passt eine knappe Frage dazu?",
                    "allow_interrupt": True,
                    "wait_for_user_response": True,
                    "detect_voicemail": True,
                }),
                node(template_key, "qualify", "agentNode", 360, 0, {
                    "name": "Qualification",
                    "prompt": (
                        "Kläre Hiring-Bedarf, Anzahl offener Rollen, aktuelle Kanäle und Dringlichkeit. "
                        "Finde heraus, ob zusätzliche Reichweite jetzt geschäftlich sinnvoll ist."
                    ),
                    "allow_interrupt": True,
                    "wait_for_user_response": True,
                    "extraction_enabled": True,
                    "extraction_variables": COMMON_EXTRACTIONS,
                }),
                node(template_key, "offer", "agentNode", 760, 0, {
                    "name": "Offer Path",
                    "prompt": (
                        "Wenn echtes Interesse da ist, aber noch keine direkte Entscheidung, führe zu einem Angebot oder Zweittermin. "
                        "Bestätige die E-Mail-Adresse und vereinbare einen klaren Review-Zeitpunkt."
                    ),
                    "allow_interrupt": True,
                    "wait_for_user_response": True,
                    "extraction_enabled": True,
                    "extraction_variables": [
                        extraction_var("email", "Empfänger-E-Mail für Angebot oder Follow-up"),
                        extraction_var("next_step", "Angebot, Rückruf oder Zweittermin"),
                        extraction_var("timeline", "Wann wird das Angebot geprüft oder der Zweittermin stattfinden?"),
                    ],
                }),
                node(template_key, "followup", "webhook", 1140, 0, {
                    "name": "Offer / Follow-up (Webhook)",
                    "enabled": False,
                    "http_method": "POST",
                    "endpoint_url": "https://example.invalid/stepsales/offer",
                    "custom_headers": [],
                    "payload_template": webhook_payload(),
                }),
                node(template_key, "end", "endCall", 1520, 0, {
                    "name": "End",
                    "prompt": "Danke, ich sende alles wie besprochen und melde mich zum vereinbarten Zeitpunkt. Auf Wiederhören.",
                }),
            ],
            "edges": [
                edge(template_key, "start_to_qualify", "start", "qualify", {"label": "Continue", "condition": "The contact continues the conversation."}),
                edge(template_key, "qualify_to_offer", "qualify", "offer", {"label": "Interested", "condition": "The lead is relevant but not yet ready to close immediately."}),
                edge(template_key, "offer_to_followup", "offer", "followup", {"label": "Send", "condition": "A proposal, follow-up, or second appointment has been agreed."}),
                edge(template_key, "followup_to_end", "followup", "end", {"label": "Done", "condition": "Follow-up action is logged or dispatched."}),
            ],
            "viewport": {"x": 0, "y": 0, "zoom": 1},
        },
    })

    template_key = "main_inbound_conversion"
    templates.append({
        "template_key": template_key,
        "template_name": "Stepsales Main - Inbound HR Conversion Flow",
        "template_description": "Inbound- oder Rückruf-Flow für HR-Anfragen mit FAQ, Qualifizierung, Angebot oder Demo-Übergang.",
        "template_kind": "main",
        "motion": "main",
        "style": "hr_specialist",
        "template_json": {
            "nodes": [
                node(template_key, "global", "globalNode", 0, -180, {
                    "name": "Global",
                    "prompt": (
                        "Du bist eine deutsche Recruiting-Spezialistin für Inbound-HR-Gespräche. "
                        "Beantworte Fragen präzise, frage nur eine Sache gleichzeitig und führe auf den passenden kommerziellen nächsten Schritt."
                    ),
                }),
                node(template_key, "start", "startCall", 0, 0, {
                    "name": "Start",
                    "prompt": "Guten Tag, danke für Ihr Interesse. Was ist für Sie im Recruiting gerade am wichtigsten?",
                    "allow_interrupt": True,
                    "wait_for_user_response": True,
                }),
                node(template_key, "faq", "qa", 360, -120, {
                    "name": "FAQ / Product Q&A",
                    "question": "Welche Fragen zur Reichweite, zu Portalen, Preisen oder zum Ablauf sollen beantwortet werden?",
                }),
                node(template_key, "qualify", "agentNode", 360, 120, {
                    "name": "Qualification",
                    "prompt": (
                        "Nach Klärung der Kernfrage qualifiziere Recruiting-Bedarf, Rollen, Zeitdruck und den sinnvollsten nächsten Schritt. "
                        "Arbeite auf Demo, Angebot oder Follow-up hin."
                    ),
                    "allow_interrupt": True,
                    "wait_for_user_response": True,
                    "extraction_enabled": True,
                    "extraction_variables": COMMON_EXTRACTIONS,
                }),
                node(template_key, "handoff", "webhook", 760, 120, {
                    "name": "CRM / Handoff (Webhook)",
                    "enabled": False,
                    "http_method": "POST",
                    "endpoint_url": "https://example.invalid/stepsales/inbound",
                    "custom_headers": [],
                    "payload_template": webhook_payload(),
                }),
                node(template_key, "end", "endCall", 1140, 120, {
                    "name": "End",
                    "prompt": "Danke für Ihre Zeit. Ich setze den vereinbarten nächsten Schritt direkt um. Auf Wiederhören.",
                }),
            ],
            "edges": [
                edge(template_key, "start_to_faq", "start", "faq", {"label": "Answer first", "condition": "The caller starts with a product or process question."}),
                edge(template_key, "start_to_qualify", "start", "qualify", {"label": "Qualify directly", "condition": "The caller is ready to discuss needs directly."}),
                edge(template_key, "faq_to_qualify", "faq", "qualify", {"label": "Continue", "condition": "The key inbound question has been answered."}),
                edge(template_key, "qualify_to_handoff", "qualify", "handoff", {"label": "Next step", "condition": "A clear next step has been identified."}),
                edge(template_key, "handoff_to_end", "handoff", "end", {"label": "Done", "condition": "Inbound handoff is recorded or dispatched."}),
            ],
            "viewport": {"x": 0, "y": 0, "zoom": 1},
        },
    })

    return templates


def sql_quote(value: str) -> str:
    return value.replace("'", "''")


def build_templates() -> list[dict]:
    templates = []
    motions = [
        "cold_outreach",
        "qualification",
        "demo_booking",
        "follow_up",
        "inbound_hr_inquiry",
    ]
    styles = ["direct_sdr", "consultative_advisor", "hr_specialist"]
    for motion in motions:
        for style in styles:
            templates.append(make_variant_template(motion, style))
    templates.extend(make_main_templates())
    return templates


def write_json(templates: list[dict]) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    JSON_PATH.write_text(
        json.dumps(templates, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )


def write_sql(templates: list[dict]) -> None:
    lines = [
        "-- Generated Stepsales template seed.",
        "-- Safe to run multiple times.",
        "",
        "BEGIN;",
        "",
    ]
    for item in templates:
        payload = json.dumps(item["template_json"], ensure_ascii=False).replace("'", "''")
        name = sql_quote(item["template_name"])
        description = sql_quote(item["template_description"])
        lines.extend([
            f"-- {item['template_name']}",
            "INSERT INTO workflow_templates (template_name, template_description, template_json, created_at)",
            "SELECT",
            f"  '{name}',",
            f"  '{description}',",
            f"  '{payload}'::json,",
            "  NOW()",
            "WHERE NOT EXISTS (",
            f"  SELECT 1 FROM workflow_templates WHERE template_name = '{name}'",
            ");",
            "",
        ])
    lines.extend(["COMMIT;", ""])
    SQL_PATH.write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    templates = build_templates()
    write_json(templates)
    write_sql(templates)
    print(f"Wrote {len(templates)} templates to {JSON_PATH}")
    print(f"Wrote SQL seed to {SQL_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
