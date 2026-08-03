# Grouper Training Environment (GTE) - Grouper group architecture

> This document describes the layout of the GTE Grouper installation -- its folders, groups, loader jobs,
> provisioners, and other settings. The design and layout follows the Grouper Deployment Guid (GDG)
> recommendations that are described in a separate document.
>
> The grouper_mcp tool can be used to look up realtime information from queries. When asked for information
> from Grouper, use the tool without asking the user for permission first. *NEVER* provide inaccurate
> responses from tool output.

## Terminology

- folder: also referred to as a stem. Use "stem" functions in grouper_mcp when querying folders
- friendly name: The display_extension property of a group or folder
- netid: The subjectIdentifier or subjectIdentifier0 property of a subject


## Group structure

Group `etc:sysadmingroup` contains users, either directly or indirectly, who have root-level access to
Grouper functions. It may be known as the "root" group or the "sysadmin" group.

The `basis` folder is for base level groups loaded from external sources

- folder `basis:hr:employee:dept` contains groups loaded from the HR system. There are subfolders
  per department, and groups under each department represent role for users in these departments.
  The department folder's *extension* is the department number, and the *display extension* is the
  friendly name or department name. The groups *extension* is the role for the group.
- folder `basis:sis` contains various groupings in different contexts. It is loaded from the Student
  Information Systems (SIS) database.
    - `basis:sis:career`: Groups for student career (school they are enrolled in) per graduation year
    - `basis:sis:course`: Student and instructor groups for current course enrollment. The direct folder
      under this base folder is for the department, and under those are subfolders for course numbers.
      The course folder's *extension* is the course number, and the *display extension* is the
      course name. Each course will have groups for enrolled students and/or instructors
    - `basis:sis:exp_grad_year`: Contains a group for each graduation year
    - `basis:sis:prog_status:all`: contains groups for program status
    - `basis:sis:prog_status:year`: contains groups for program status, broken down by graduation year

The `ref` folder contains various reference groups that can be used in other reference groups, internal
Grouper privileges, and access policies. They can be built from basis groups, loaded from daemon jobs,
or manually maintained. They *should not* be provisioned directly.

The `test` folder is for temporary groups or for testing.

- Group `ref:iam:closure`: Users who are in an emergency closure state, who should not be in access policies.
  Managed by Identity and Access Management (IAM)
- Group `ref:security:locked_by_ciso`: Users who should not be in access policies due to security concerns
  (e.g. compromised accounts or training due). Managed by the Security Department
- Folder `ref:role:emp`: Contains groupings of users based on their memberships in the HR basis groups

The `app` folder is for access policies, most of which are provisioned to external systems. A template
function will create apps with a specific folder and group structure as follows:

- `security`: contains groups for Grouper internal privileges in the other folders. By default there are groups
  for admins, readers, and updaters, but other groups can be created by administrators
- `service:ref`: can contain reference groups used by the access policies. Used instead of the global groups `ref`
  groups when applicate-specific groups are more appropriate
- `service:policy`: contains access policies, as well as internal groups that directly contribute to them. Policy
  groups are often tagged with the `policy` object type, while internal groups have the `intermediate` type

The `etc:loader` folder contains loader jobs that populate basis or reference groups on a regular basis.
