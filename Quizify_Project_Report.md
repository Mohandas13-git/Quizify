# Project Title
**QUIZIFY — Secure Exam Platform**

## Objectives
- **Secure Assessments:** Provide a robust, anti-cheat environment for conducting live exams using real-time tab-switch detection and strict time-bound access.
- **Role-Based Access:** Implement specialized dashboards and workflows for students and teachers (e.g., restricted to university email domains).
- **Automated Evaluation:** Enable automatic server-side grading with support for various question types, and maintain transparent global and exam-specific leaderboards.
- **Resilience:** Ensure a seamless experience even during intermittent connectivity issues by providing robust offline-handling mechanisms and autosave functionality.
- **Easy Management:** Allow educators to efficiently create, schedule, and grade exams, as well as export results seamlessly.

## Software and Hardware Requirements

### Software Requirements
- **Frontend Framework:** Flutter SDK (Dart)
- **Backend & Database:** Supabase (PostgreSQL)
- **Languages:** Dart, SQL (PL/pgSQL for secure server-side logic)
- **Target Platforms:** Android, iOS, Web
- **Development Environment:** Visual Studio Code or Android Studio

### Hardware Requirements
- **Development:** PC or Laptop with minimum 8GB RAM (16GB recommended) and 10GB free storage space.
- **Client (Student/Teacher):** Any standard smartphone (Android/iOS) or PC/Laptop with a stable internet connection for exam submissions.

## ER Diagram

Below is the Entity-Relationship mapping for the Supabase backend architecture:

![ER Diagram](diagram.png)

## Conclusion and Future Scope

### Conclusion
Quizify successfully addresses the critical need for a reliable, secure, and user-friendly online examination platform. By integrating real-time anti-cheat mechanisms directly tied to a scalable Supabase backend, the application guarantees fair assessment and provides a highly responsive experience for both students taking tests and instructors managing them.

### Future Scope
- **AI-Based Proctoring:** Integration of computer vision to detect multiple faces, absence of the candidate, or suspicious eye movements through the device camera.
- **Advanced Question Types:** Support for programming questions with an embedded, sandboxed code compiler for practical computer science assessments.
- **Enterprise Integration:** Expanding the platform to support institution-wide integration via standard SSO (Single Sign-On) protocols.
- **Deep Analytics:** Providing comprehensive analytical reports and trend graphs for students to visualize performance over time, and for teachers to identify common areas of difficulty.
