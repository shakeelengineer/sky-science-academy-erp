# SkyPro data mapping

The mobile app uses the existing Supabase tables. Each academy has its own
academy ID. Student grades and sections come from the associated class row.

| Table | App use |
| --- | --- |
| academies | Academy name and logo in the signed-in header |
| profiles | Staff name, role and academy association |
| classes | Grade and section selected during admission |
| students | Admission ID, name, guardian, phone, roll number, monthly fee, admission date and status |
| teacher_assignments | Teacher class assignments in Staff management |
| attendance | Daily attendance status by student and class |
| fee_payments | Recorded payments for a student and month |
| notices | Academy announcements |
| fee_structure | Available in the schema for fee definitions. Monthly balances currently use the student's monthly fee |
| audit_log | Database audit history |
| app_versions | Version information available in the database |

## Admission

The form creates an admission ID and saves the selected class, section,
student details, guardian contact, roll number, monthly fee and admission date.
The initial status is Active. Editing an existing record preserves its
admission ID. Recording a payment is a separate action in Fees.

The class grade belongs to `classes.grade`, and `students.class_id` references
the class. The student row does not contain a `grade` column.
