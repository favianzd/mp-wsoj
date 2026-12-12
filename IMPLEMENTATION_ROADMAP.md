# IMPLEMENTATION ROADMAP
# WeatherFlow — Mini Project Workshop Sistem Operasi dan Jaringan

## Project Status

Current phase: Phase 9 (final audit, UI redesign, tag `v1.0.0`, report, and presentation). Phases 0–8 (including 18/18 E2E integration testing on the integration VM) completed on 11 Dec 2026; see `docs/plan/RENCANA_KERJA.md`.

Deadline:
- Report: 13 December 2026.
- Presentation and demonstration: 14 December 2026.

Development principle:

COMPLETE FIRST, POLISH SECOND.

Do not proceed to the next major phase until the current phase has been verified.

---

## PHASE 0 — Requirement Analysis and Team Preparation

### Objectives
Understand the lecturer's requirements and prepare the team.

### Tasks
- Read the original project PPT.
- Extract every mandatory requirement.
- Create REQUIREMENT_CHECKLIST.md.
- Explain the Data Engineer role.
- Explain the System Administrator role.
- Explain the DevOps Engineer role.
- Compare responsibilities and dependencies.
- Prepare a team briefing.
- Allow members to select roles.
- Record final role allocation.

### Deliverables
- Requirement checklist.
- Team briefing.
- TEAM_RESPONSIBILITIES.md.
- Confirmed role allocation.

### Acceptance Criteria
- All lecturer requirements are documented.
- Every team member understands the three roles.
- Each mandatory responsibility has an owner.
- No role is assigned based on unsupported assumptions.

---

## PHASE 1 — Project Architecture and Technical Planning

### Objectives
Design a simple architecture that satisfies all requirements.

### Tasks
- Evaluate suitable public APIs.
- Test API connectivity.
- Select the final dataset.
- Define the data flow.
- Define the local web server log source.
- Define the data directory structure.
- Define file naming conventions.
- Define CSV schemas.
- Define dashboard content.
- Define GitHub workflow.
- Define deployment strategy.
- Define the integration environment.

### Suggested Initial Data Flow

Public API
→ Raw JSON
→ Bash Processing
→ Clean CSV
→ Statistical Summary
→ Local Storage
→ Apache Dashboard

Local Apache Access Logs
→ Log Extraction
→ Log Processing
→ Summary Information
→ Dashboard

Automation:
Cron
→ Pipeline Execution
→ Execution Logs
→ Resource Monitoring
→ Backup

Deployment:
GitHub
→ Branching
→ Git Hook
→ Deployment
→ Apache Web Root

### Deliverables
- Architecture diagram.
- PROJECT_CONTEXT.md.
- Data flow documentation.
- Initial repository structure.
- Technical decision log.

### Acceptance Criteria
- Every mandatory requirement has a corresponding implementation plan.
- Input and output formats are defined.
- Component dependencies are clear.
- No unnecessary technology is introduced.

---

## PHASE 2 — Environment and Network Preparation

### Objectives
Prepare the Debian 13 environment for development and integration.

### Tasks
- Inspect Debian version.
- Inspect VM network configuration.
- Verify internet connectivity.
- Test DNS resolution.
- Install necessary packages.
- Configure Git.
- Install Apache2.
- Verify Apache service.
- Understand Apache document root.
- Identify Apache access and error logs.

### Deliverables
- Environment setup documentation.
- Verified Debian environment.
- Working network connection.
- Working Apache installation.

### Acceptance Criteria
- Debian 13 is verified.
- Internet connectivity works.
- DNS resolution works.
- Required tools are installed.
- Apache serves a test page.
- Apache logs are accessible.

---

## PHASE 3 — Data Ingestion

### Objectives
Retrieve external API data and local Apache logs.

### Tasks
- Implement network connectivity checks.
- Implement API availability checks.
- Retrieve raw API responses using Bash and curl.
- Validate JSON responses.
- Store raw data.
- Retrieve Apache access logs.
- Handle failed requests.
- Record ingestion execution logs.

### Deliverables
- Network check script.
- API ingestion script.
- Raw JSON files.
- Apache log extraction procedure.
- Ingestion logs.

### Acceptance Criteria
- The script detects connectivity problems.
- Valid API data is retrieved.
- Invalid responses are handled.
- Raw data is stored correctly.
- Apache access logs can be retrieved.
- Errors are recorded.

---

## PHASE 4 — Data Cleaning and Transformation

### Objectives
Transform raw data into structured and usable datasets.

### Tasks
- Parse JSON data.
- Extract relevant fields.
- Clean and normalize values.
- Use Linux pipelines.
- Generate CSV files.
- Calculate simple statistical summaries.
- Process Apache access log information.
- Organize output by date.

### Deliverables
- Data transformation scripts.
- Clean CSV files.
- Statistical summary files.
- Processed web server log summaries.
- Date-based storage structure.

### Acceptance Criteria
- CSV files follow a consistent schema.
- Missing or invalid values are handled appropriately.
- Statistical calculations are correct.
- Data is stored in the intended date structure.
- Processing can be repeated without corrupting previous results.

---

## PHASE 5 — Automation, Security and Backup

### Objectives
Automate the pipeline and implement basic operational safeguards.

### Tasks
- Create cron jobs.
- Configure execution schedules.
- Record pipeline execution logs.
- Monitor resource usage.
- Configure file and directory permissions.
- Apply appropriate ownership.
- Create automated backup scripts.
- Test backup restoration.
- Handle failed automated executions.

### Deliverables
- Cron configuration.
- Automation scripts.
- Execution logs.
- Resource monitoring records.
- Permission documentation.
- Backup and restore scripts.

### Acceptance Criteria
- Cron executes the pipeline automatically.
- Execution results are recorded.
- Resource information can be inspected.
- Permissions are appropriately restricted.
- Backups are created automatically.
- A backup can be restored successfully.

---

## PHASE 6 — Apache Data Portal

### Objectives
Present processed data through a local web portal.

### Tasks
- Configure Apache document root.
- Create HTML structure.
- Create CSS styling.
- Display processed weather data.
- Display simple statistics.
- Display a data table.
- Display last update information.
- Display basic pipeline status.
- Display basic server log information.
- Verify file permissions and accessibility.

### Deliverables
- Working Apache portal.
- HTML and CSS files.
- Data visualization.
- Local dashboard documentation.

### Acceptance Criteria
- Portal is accessible through a browser.
- Processed data is displayed correctly.
- Dashboard is visually clean and readable.
- Data updates when the pipeline produces new output.
- No unnecessary backend framework is required.

---

## PHASE 7 — Git Collaboration and Auto-Deploy

### Objectives
Manage source code collaboratively and automate deployment.

### Tasks
- Create GitHub repository.
- Configure team access.
- Define branch naming conventions.
- Implement branching workflow.
- Practice commit, push, pull, and merge.
- Test integration between branches.
- Implement Git Hook.
- Define deployment behavior.
- Automate website updates.
- Verify deployment through Apache.

### Deliverables
- GitHub repository.
- Branching documentation.
- Git Hook implementation.
- Deployment script or mechanism.
- Auto-deploy verification records.

### Acceptance Criteria
- Team members can collaborate through GitHub.
- Branching workflow works.
- Git Hook triggers the intended operation.
- Website updates are deployed automatically.
- Deployed changes are visible through the browser.
- Deployment errors can be identified.

---

## PHASE 8 — End-to-End Integration Testing

### Objectives
Verify the complete system rather than isolated components.

### Test Sequence

1. Verify network connectivity.
2. Request data from the public API.
3. Retrieve Apache access logs.
4. Execute data cleaning.
5. Generate CSV files.
6. Generate statistical summaries.
7. Verify date-based storage.
8. Execute scheduled automation.
9. Verify execution logs.
10. Verify resource monitoring.
11. Verify permissions.
12. Create and restore backup.
13. Open the Apache portal.
14. Verify dashboard data.
15. Perform Git operations.
16. Trigger Git Hook.
17. Verify automatic deployment.

### Deliverables
- Integration test results.
- Troubleshooting documentation.
- Screenshots and terminal evidence.
- Final requirement checklist.

### Acceptance Criteria
- All mandatory requirements pass their individual tests.
- The complete pipeline works.
- The system can recover from expected failures.
- The demo environment is repeatable.

---

## PHASE 9 — Documentation and Presentation

### Objectives
Prepare academic deliverables and ensure every team member understands the system.

### Report
Prepare:
- Background.
- Objectives.
- Benefits.
- Implementation steps.
- Source code.
- Documentation of results.
- Conclusion.

### Presentation
Prepare slides covering:
- Background.
- Objectives.
- Benefits.
- Architecture overview.
- Live demonstration.
- Conclusion.

### Demo Strategy
Prepare a repeatable five-minute demonstration.

Suggested sequence:
1. Show the running Apache portal.
2. Trigger or show the automated pipeline.
3. Show processed CSV and statistics.
4. Show Apache access log processing.
5. Show automation, backup, and execution logs.
6. Demonstrate Git Hook and deployment.

Adjust the sequence based on the actual implementation and available time.

### Q&A Preparation
Create a question bank covering:
- Linux fundamentals.
- Networking.
- Bash scripting.
- Linux pipelines.
- API communication.
- Apache.
- Access logs.
- Cron.
- Permissions.
- Backup.
- Git branching.
- Git Hook.
- Auto-deploy.
- Overall system architecture.

Each team member must understand the overall system, not only their own assigned component.

### Final Acceptance Criteria
- All mandatory requirements are completed.
- All implementation claims have supporting evidence.
- Report is submitted before the deadline.
- Presentation is ready.
- Demo is tested on the main integration laptop.
- All members can explain the system.

---

## GLOBAL RULES

1. Never mark a task complete without verification.
2. Keep a record of technical decisions.
3. Update the requirement checklist continuously.
4. Maintain documentation alongside implementation.
5. Avoid unnecessary scope expansion.
6. Keep a fallback dataset for the public API.
7. Test on the actual integration environment.
8. Explain every major implementation to the user.
9. Do not proceed through major checkpoints without user confirmation.
10. Prioritize working functionality over visual polish.