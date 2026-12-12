# PROJECT CONTEXT
# Mini Project Workshop Sistem Operasi dan Jaringan

## 1. Project Identity

Project name: WeatherFlow (final, 12 Dec 2026)

Project concept:
End-to-End Automated Data Pipeline & Self-Hosted Data Portal.

The team will build an automated system that retrieves public API data and local web server logs, processes them using Linux and Bash pipelines, stores and backs up the results, and presents the processed data through a locally hosted Apache web portal.

The project name "WeatherFlow" was confirmed on 12 Dec 2026 (K2); the public API dataset (Open-Meteo, Surabaya) was confirmed on 2 Dec 2026.

## 2. Academic Requirements

Lecturer sources (both mandatory):
- `Mini Project_1796012351477.pptx`: project overview, 5 stages, roles, report, schedule.
- `Alur Kerja Mini Project.pdf` (received 3 Dec 2026): detailed workflow. Adds: ping/nc network check, curl/wget, grep/awk/sed/jq/sort/uniq, `data/raw/YYYY-MM-DD/` and `data/clean/YYYY-MM-DD/`, archiving old data with tar/gzip, resource logging with ps/top, only the pipeline user may execute scripts and write data, backup of clean data via rsync over SSH key-based authentication to another directory/user/VM, dashboard with CSV download links and pipeline health status, branches main/dev/feature, .gitignore for raw data, version tagging, post-merge/post-commit hook that re-runs the pipeline on updates to main.

Both lecturer files are excluded from the public repository via .gitignore. The traceability matrix is REQUIREMENT_CHECKLIST.md.

The project must cover five major areas:

### A. Data Ingestion & Network Check
- Bash-based network connectivity check.
- Retrieve raw data from a public API.
- Retrieve local web server access logs.

### B. Data Cleaning & Transformation
- Linux pipeline processing.
- Data cleaning.
- CSV generation.
- Simple statistical summaries.
- Structured storage based on date.

### C. Automation, Security & Backup
- Cron scheduling.
- Execution logs.
- Resource usage monitoring.
- Linux permission management.
- Automated backup.

### D. Data Serving
- Apache web server.
- Simple HTML and CSS visualization.
- Display processed data through a local web portal.

### E. Version Control & Auto-Deploy
- Git branching workflow.
- Git hooks.
- Automated update and deployment of the web portal.

## 3. Team Structure

Team size: 3 students.

Members and confirmed roles (agreed 2 December 2026):
- Favian (user): DevOps Engineer. Also owns the integration VM on his laptop.
- Kia: Data Engineer.
- Marvin: System Administrator.

Dashboard ownership: Option A. DevOps builds the HTML template and CSS; the Data Engineer builds the render script that fills the template from CSV.

File-level ownership and integration contracts: docs/architecture/ARCHITECTURE.md.

### Role 1: Data Engineer

Main responsibilities:
- Public API research.
- API connectivity and data ingestion.
- Bash data processing scripts.
- Linux pipeline development.
- Data cleaning and transformation.
- CSV and statistical summaries.
- Data format and storage consistency.

### Role 2: System Administrator

Main responsibilities:
- Debian 13 environment.
- Network configuration and testing.
- Apache installation and configuration.
- Access log management.
- File ownership and permissions.
- Cron automation.
- Backup mechanisms.
- Resource and execution monitoring.

### Role 3: DevOps Engineer

Main responsibilities:
- GitHub repository management.
- Branching and collaboration workflow.
- Git hooks.
- Deployment automation.
- Integration of application components.
- End-to-end deployment testing.

These are preliminary responsibility boundaries. Final allocation must be decided collaboratively.

### Team Allocation Strategy

The user intends to:
1. Brief both teammates about all three roles.
2. Explain each role's responsibilities and expected workload.
3. Allow teammates to select their preferred roles.
4. Take the remaining role.

Outcome (2 Dec 2026): the user took the remaining role, DevOps Engineer. This does not make the user team leader by default.

## 4. Development Environment

Host operating systems:
- Windows 10.
- Windows 11.

Virtualization:
- Oracle VirtualBox.

Guest operating system:
- Debian 13.

Version control:
- GitHub.

Code editor:
- Visual Studio Code.

AI assistant:
- Claude Code Desktop GUI.

Each team member already has a Debian 13 VM.

Development strategy:
- Each member develops and tests their assigned component in their own VM.
- All components are integrated on the user's laptop and Debian VM.
- Team members participate in integration and end-to-end testing.

The user's laptop will be the primary demonstration environment.

## 5. Project Design Direction

Target complexity:
Professional but simple.

The system should be complete, understandable, reliable, and easy to demonstrate.

Avoid unnecessary technologies, frameworks, and complicated architecture.

### Dashboard Direction

Style:
Modern, minimal, clean, and simple.

Implementation:
HTML and CSS as required by the lecturer.

Preferred content:
- Basic weather statistics.
- Simple chart or visualization.
- Processed data table.
- Last data update.
- Basic pipeline execution status.
- Basic server operational information.

Do not overcomplicate the dashboard.

## 6. Candidate Data Source

Initial candidate:
Open-Meteo public weather API.

Reasons for consideration:
- Structured weather data.
- Suitable for simple statistics.
- Suitable for date-based data storage.
- Can be visualized in a simple dashboard.
- No API key required for eligible non-commercial use.

Important:
This is only a candidate, not a final decision.

Before adopting it:
- Verify API availability and documentation.
- Verify usage conditions.
- Select suitable endpoints and parameters.
- Test the response format.
- Ensure the data supports the complete pipeline.
- Prepare local fallback data for demonstration.

Other public APIs may be considered if they are more appropriate.

## 7. Suggested Technical Components

Potential components:
- Bash.
- curl.
- jq.
- awk.
- grep.
- sed.
- cron.
- Apache2.
- Git.
- HTML.
- CSS.

These are implementation candidates, not mandatory additions to every component.

Use tools that are compatible with Debian 13 and justified by the project requirements.

## 8. Collaboration Strategy

The team will use GitHub.

All members must understand:
- Repository cloning.
- Branch creation.
- Commit.
- Push and pull.
- Pull requests or equivalent review.
- Merge conflict resolution.
- Integration testing.

The exact branching strategy and Git Hook design must be decided during architecture planning.

## 9. Learning Objectives

The user wants to understand the whole system, not only their assigned role.

Claude must help the user understand:
- Linux and Debian administration.
- Networking and protocols.
- Bash scripting.
- Linux pipelines.
- Data ingestion and transformation.
- Apache and web server logs.
- Cron and process automation.
- Permissions and backup.
- Git and deployment.
- Component integration.

Create personal learning notes separately from the team's formal report.

## 10. Academic Deliverables

The report must include:
- Background.
- Objectives.
- Benefits.
- Work documentation.
- Implementation steps.
- Source code.
- Conclusion.

Presentation requirements:
- Background.
- Objectives.
- Benefits.
- Live demonstration.
- Conclusion.

Time allocation:
- Presentation: 10 minutes.
- Demo: 5 minutes.
- Q&A: 5 minutes.

Presentation date:
14 December 2026.

Report submission:
H-1 before the demonstration, expected 13 December 2026.

## 11. Project Decision Log

| Decision | Status |
|---|---|
| Team size of three | Confirmed |
| Debian 13 | Confirmed |
| VirtualBox | Confirmed |
| GitHub | Confirmed |
| Claude Code Desktop | Confirmed |
| Individual development | Confirmed |
| Shared integration | Confirmed |
| Modern simple dashboard | Confirmed |
| Final roles | Confirmed 2 Dec 2026 (Favian=DevOps, Kia=Data Engineer, Marvin=SysAdmin) |
| Dashboard ownership | Confirmed 2 Dec 2026 (Option A) |
| Public API | Confirmed 2 Dec 2026: Open-Meteo, Surabaya (verified from Debian 13 VM on 7 Dec and E2E 11 Dec 2026) |
| Project name | Confirmed 12 Dec 2026: "WeatherFlow" (K2) |
| Detailed architecture | Approved 2 Dec 2026 (docs/architecture/ARCHITECTURE.md) |
| Repository structure | Approved 2 Dec 2026 (ARCHITECTURE.md §3); pushed to github.com/favianzd/mp-wsoj on 3 Dec 2026 (main, dev, tag v0.1.0) |
| Repository visibility | Confirmed 2 Dec 2026: public |
| Backup every 6 h (K11), LC_ALL=C (K12), single RUN_DATE (K13) | Confirmed 2 Dec 2026 |
| Scheduled `git pull` via cron | Decided 11 Dec 2026 (K27): manual `git pull origin main` as `weatherflow` (not cron) |
| Architecture v2 changes from lecturer PDF (K5, K6, K11, K14–K20) | Confirmed 4 Dec 2026 |
| CLAUDE.md excluded from public repo | Confirmed 3 Dec 2026 |

Update this document whenever an important project decision changes.

Never silently change a confirmed decision.