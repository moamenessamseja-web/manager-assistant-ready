# Owner's Standing Brief

## Original implementation request — verbatim

Manager Assistant — Field-Driven Product Development

First, thank you for your previous work. Build #97 was successfully built and manually installed by the owner, and the current application is working well.

We are now refining the product based on actual interviews and field observations collected from café owners on November 21–22, 2026.

This is a transition from development to real-world commercial deployment.

Important: Field observations and the owner's operational experience are the primary product requirements. Do not replace them with assumptions about how cafés should operate.

Repository:
"https://github.com/moamenessamseja-web/manager-assistant-ready" (https://github.com/moamenessamseja-web/manager-assistant-ready)

1. Before Implementation — Audit the Existing Application

Inspect the latest project state, existing screens, navigation, data models, storage, and ".agent/" documentation.

Build #97 is the current owner-confirmed working baseline.

Identify what is already implemented and working before changing anything.

Several features mentioned below already exist in the application. Do not rebuild, duplicate, or unnecessarily redesign them.

Preserve existing architecture, data, functionality, and working user flows.

Work on a feature branch. Do not merge into "main" without owner approval.

2. P0 — Reliable Backup and Restore

This is a critical commercial requirement.

The application stores business records locally. Losing a phone must not mean losing the café's financial history.

First inspect the actual persistence implementation. Do not assume SQLite or introduce a new database simply to implement backup.

Implement a reliable backup and restoration mechanism covering all business data, including:

- Employees and attendance.
- Suppliers and transactions.
- Customers and receivables.
- Advances and financial records.
- Reminders and commitments.
- Daily reports and operational records.
- Business settings and customization.

Requirements:

- Export a complete backup into a portable file.
- Allow saving and sharing through Android's native sharing mechanisms.
- Allow selecting and restoring a previously exported backup.
- Include schema/version information and backup timestamps.
- Validate file integrity and compatibility before restoration.
- Create an automatic safety backup of current data before replacing it.
- Never partially restore an invalid or incompatible file.
- Avoid duplicate records and preserve IDs and transaction relationships.
- Provide clear Arabic confirmation and error messages.

Test the complete export → restore → data comparison cycle, including financial balances and transaction counts.

Do not claim backup reliability until restoration has been tested successfully.

3. P0 — Daily Closing and Financial Accuracy

Respect the actual café operating model:

The café closes its business day once. It does not require a separate financial closing for every shift.

A business day may contain two or more employee shifts. The daily closing must aggregate the recorded activity across the entire business day.

Do not introduce mandatory individual shift-closing procedures.

Inspect the existing financial records and daily/weekly summaries before implementation.

Ensure the daily closing distinguishes:

- Cash sales and other recorded income.
- Customer debt sales.
- Collections of previous customer debts.
- Supplier purchases and credit deliveries.
- Supplier payments.
- Employee advances.
- Salaries and operational expenses.
- Other recorded cash movements.

Distinguish cash movement from accounting balances.

For example:

- A credit sale increases customer receivables, not cash received.
- Collecting an old debt increases cash and reduces receivables.
- A credit supplier delivery increases supplier liabilities, not cash expenses.
- Paying a supplier reduces cash and outstanding liabilities.

Show the actual recorded cash movement and outstanding balances separately.

Do not label cash movement as net profit.

Preserve the existing weekly calculations and correct any inconsistencies discovered during the audit.

4. P0 — Café Shortages and Purchase Needs

This is a high-priority feature based on direct market feedback.

Café owners need a simple way to remember and follow items that need replenishment.

Implement a practical Shortages / Purchase Needs section accessible through the existing side navigation.

It should allow users to:

- Add an item or supply.
- Specify the required quantity and unit.
- Add optional notes.
- Associate an item with an existing supplier when appropriate.
- Track its status: pending, ordered, or purchased.
- Mark items as completed.
- Review outstanding shortages.
- Preserve useful history.

Examples:

- Coffee beans — 5 kg.
- Milk — 12 liters.
- Sugar — 10 kg.
- Disposable cups — 500 pieces.

Keep entry fast and simple, with Arabic labels.

IMPORTANT:
This is a purchase-needs list, NOT a complete inventory system.

Do not introduce stock accounting, automatic stock deductions, or inventory valuation.

Do not mix purchase requests with actual supplier deliveries or financial transactions.

5. P1 — Café Identity and Personalization

The owner should feel that Manager Assistant is configured for their own business.

Replace the generic application icon/branding in the relevant application header with:

- A café logo or image uploaded from the phone.
- The café's name displayed prominently instead of the generic "Manager Assistant" title.

Inspect the existing image-upload implementation in the Employees screen.

Reuse the established image-selection, storage, and display patterns wherever possible.

Requirements:

- Select an image from the phone.
- Preview and replace it.
- Persist the image locally.
- Display the café name and image consistently.
- Handle missing images and long café names gracefully.
- Do not require rebuilding the APK for each customer.

Keep application identity and technical package identifiers unchanged.

The existing Demo Café used by the owner for sales presentations must remain functional. Do not replace it or introduce unnecessary changes to its data.

6. P1 — Terminology and Existing Screens

Apply the following terminology updates without losing existing functionality:

- "الذاكرة" → "الدفتر"
- "بريف الأسبوع" → "تقرير الأسبوع"

The existing Memory screen contains useful operational history, including recent activities. Preserve its functionality and records when renaming it.

Likewise, preserve all existing Weekly Brief calculations and interactions when renaming it to Weekly Report.

Review navigation labels, page titles, empty states, instructions, and related references to ensure consistency.

Use clear, natural Egyptian Arabic where appropriate, without sacrificing financial accuracy.

7. P1 — Financial Auditability

Financial transactions must remain trustworthy.

Inspect existing edit and delete operations.

Implement or improve a safe correction mechanism:

- Corrections must not silently erase financial history.
- Record the original transaction and its correction/cancellation.
- Preserve the reason and relevant timestamps.
- Recalculate balances and summaries correctly.
- Prevent accidental duplicate execution.

Do not introduce unnecessary accounting complexity.

The goal is traceability and trustworthy records.

8. Preserve Existing Sales Demo and Features

The owner already has a populated demonstration café on his personal device.

This demo is used during live sales meetings to demonstrate:

- Employee management.
- Supplier operations.
- Customer receivables.
- Advances.
- Daily closing.
- Weekly reporting.

It is not a request to create another demo system.

Preserve the existing demonstration experience and avoid destructive changes to its data.

Also preserve existing functionality such as:

- Employee management and attendance.
- Supplier accounts.
- Customer receivables and chat commands.
- Reminders.
- Existing financial summaries.
- Existing image upload in employee management.
- Current navigation and dashboard features.

Do not remove working features to simplify implementation.

9. Testing and Acceptance

For every implementation phase:

- Run Flutter static analysis.
- Run existing automated tests.
- Add tests for new functionality.
- Test Arabic RTL layouts.
- Test persistence after application restart.
- Test financial calculations and transaction relationships.
- Verify that existing features have not regressed.

For backup/restore, perform an actual round-trip restoration test.

For café identity, test image selection, persistence, replacement, and missing-image fallback.

For shortages, test adding, editing, completing, and reopening outstanding items.

For daily closing, test multiple shifts aggregated into one business day, without duplicate financial counting.

10. Project Documentation and Handoff

Update the relevant ".agent/" files to reflect the actual implementation:

- IMPLEMENTATION_STATE.md
- HANDOFF.md
- CHANGELOG.md
- implementation.md
- VERIFICATION_REPORT.md
- ARCHITECTURE_AUDIT.md where necessary.

Document architectural decisions, data migrations, and known limitations.

Distinguish implemented functionality from tested functionality.

Provide a concise delivery report containing:

1. What was already implemented and preserved.
2. What was newly implemented.
3. What was changed in existing functionality.
4. Tests executed and their results.
5. Remaining limitations.
6. Build and installation instructions.

Produce a new CI build artifact after all required checks pass.

Do not merge into "main" without the owner's explicit approval.

Execution order:

1. Existing application audit.
2. Backup and restore.
3. Financial accuracy and daily closing verification.
4. Shortages management.
5. Café branding.
6. Terminology updates.
7. Financial auditability.
8. Regression testing and documentation.

Keep the implementation focused. Do not turn this work into a general redesign or introduce unrelated features.

The objective is a dependable product that can be demonstrated, configured, delivered, and used by real café owners.

## Latest owner correction — 2026-11-29 — verbatim

Shift Closing and Daily Consolidated Closing

Respect the actual café operating model:

Each shift must have its own independent closing procedure. In addition, provide an optional "Close Business Day" action that consolidates all shifts within the same business day into one final daily report.

This distinction is essential:

- Shift Closing: Each shift is closed independently, recording its transactions, cash movement, and closing balance. The owner or manager can review the accounts during shift handover.
- Daily Closing: An optional action that combines the results of all shifts recorded during the same business day into one consolidated report. It must not replace or bypass individual shift closings.

The daily closing must:

- Aggregate all closed shifts belonging to that business day.
- Clearly show each shift's individual results alongside the combined daily totals.
- Prevent duplicate counting of transactions already included in shift closings.
- Handle shifts that cross midnight according to the business-day assignment, not simply the calendar date.
- Clearly indicate which shifts have been closed and whether the daily closing has been completed.
- Preserve the underlying shift records after daily consolidation.

Ensure both shift and daily reports distinguish:

- Cash sales and other recorded income.
- Customer debt sales.
- Collections of previous customer debts.
- Supplier purchases and credit deliveries.
- Supplier payments.
- Employee advances.
- Salaries and operational expenses.
- Other recorded cash movements.

Distinguish actual cash movement from accounting balances.

For example:

- A credit sale increases customer receivables, not cash received.
- Collecting an old debt increases cash and reduces receivables.
- A credit supplier delivery increases supplier liabilities, not cash expenses.
- Paying a supplier reduces cash and outstanding liabilities.

Show actual recorded cash movement and outstanding balances separately. Do not label cash movement as net profit.

Inspect the existing financial records and daily/weekly summaries before implementation. Preserve existing data and calculations, and correct any inconsistencies discovered during the audit.
