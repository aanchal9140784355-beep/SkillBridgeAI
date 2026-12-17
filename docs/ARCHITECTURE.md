# SkillBridge AI - Architecture (summary)

```
Angular SPA (Bootstrap 5)  --HTTPS/JSON + JWT-->  ASP.NET Core Web API
                                                   |- Controllers -> Services
                                                   |- Deterministic engines (scoring, verification, gap %)
                                                   |- AI services (provider abstraction, validated JSON)
                                                   |- Code execution client (sandbox such as Judge0)
                                                   `- EF Core -> SQL Server
```

**Core rule:** AI generates and suggests (questions, extraction, roadmaps, viva feedback).
The backend decides and calculates (scores, statuses, job-readiness %). A skill becomes *Verified*
only through deterministic rules applied to recorded assessment evidence.

## Layers (backend)
| Project | Purpose |
|---|---|
| SkillBridge.Domain | Entities and constants (no dependencies) |
| SkillBridge.Application | DTOs, interfaces, exceptions, settings classes |
| SkillBridge.Infrastructure | EF Core DbContext, services that use the database |
| SkillBridge.Api | Controllers, middleware, JWT setup, Program.cs |

## Planned scoring (Phase 7-8)
```
SkillScore = 0.30*MCQ + 0.40*Practical (coding/SQL/project) + 0.30*Viva   (weights configurable;
             renormalised over the components that exist for the skill)
Verified          : score >= 70 AND at least two assessment types completed
Needs Improvement : attempted but below threshold, or fewer than two types
Not Tested        : no completed attempt
Readiness = sum(weight_i * skillCredit_i) / sum(weight_i)   (required skills weigh 2, preferred 1)
```

## Database (27 tables planned; Phase 2 implements Users and UserProfiles)
Users 1-1 UserProfiles; Users 1-* Resumes 1-* ExtractedSkills; Skills 1-* Assessments 1-* AssessmentQuestions;
Users 1-* AssessmentAttempts 1-* AssessmentAnswers; Users 1-* VivaSessions; SkillVerificationResults;
SkillPassports (unique PublicId); JobDescriptions 1-* JobRequiredSkills; SkillGapAnalyses;
LearningRoadmaps 1-* RoadmapTasks; InterviewSessions; ReassessmentHistory.

## Security already in place
BCrypt password hashing, JWT validation (issuer, audience, signature, expiry), role-based authorization,
DTO validation, global exception handler (no stack traces to users), CORS limited to the Angular origin,
secrets in .env / user-secrets (never in source), registration can only create Student accounts.
