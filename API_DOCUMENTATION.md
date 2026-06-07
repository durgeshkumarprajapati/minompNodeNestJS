# Minomp API Documentation

This document provides a comprehensive analysis and implementation guide for the Minomp backend application. It is designed to allow developers, testers, QAs, clients, or DevOps engineers to run, understand, and test every single endpoint in the application without having to dive into the codebase.

---

## PROJECT OVERVIEW

### Project Name
**Minomp** (Backend Application)

### Base URL
- Local: `http://localhost:3367` (via PM2) or `http://localhost:3000` (via nest start / default)
- Global Prefix: None

### Environment Variables Required
The application uses the NestJS Config Module (`@nestjs/config`) which loads environment variables from a `.env` file at the root directory.

| Variable | Description | Example Value |
| -------- | ----------- | ------------- |
| `PORT` | The port on which the NestJS application runs. | `3367` |
| `DB_HOST` | Host address of the MySQL database server. | `localhost` |
| `DB_PORT` | Port number for the MySQL database. | `3306` |
| `DB_USER` | MySQL database username. | `root` |
| `DB_PASS` | MySQL database password. | `password123` |
| `DB_NAME` | Name of the MySQL database. | `minomp_db` |
| `MAIL_USER` | Email username for sending OTP and scheduled reports via Nodemailer. | `minomp.alerts@gmail.com` |
| `MAIL_PASS` | App-specific password or credentials for SMTP. | `abcd efgh ijkl mnop` |
| `ACCOUNT_SID_TWILIO` | Twilio Account SID for sending SMS OTPs. | `ACXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX` |
| `AUTH_TOKEN_TWILIO` | Twilio Auth Token for API request signing. | `your_twilio_auth_token_here` |
| `TWILIO_PHONE_NUMBER` | Twilio virtual phone number from which SMS messages are sent. | `+12345678901` |

### Application Startup Commands

#### Local Development (Standard)
```bash
# Install dependencies
npm install

# Start in watch mode for development
npm run start:dev

# Start in standard development mode
npm run start

# Start in debug mode
npm run start:debug
```

#### Multi-Environment Nest Start (CLI)
```bash
# Staging Mode
npm run run_debug

# Development Mode
npm run run_developement

# Production Mode
npm run run_production
```

#### Process Management (PM2)
The project includes a PM2 startup config (`pm2/startup.json`) that registers `ts-node` to execute the source code directly.
```bash
# Start staging environment
npm run staging

# Start development environment
npm run development

# Start production environment
npm run production
```

### Database Configuration
- **Database Engine**: MySQL 8.0 (using TypeORM with `autoLoadEntities: true` and `synchronize: true`).
- **Initialization**: Run the SQL schema script in the root directory to initialize the database:
  ```bash
  mysql -u [db_user] -p [db_name] < minompDB.sql
  ```
- **Tables**: `languages`, `country_codes`, `users`, `rewards`, `custome_rewards`, `connections`, `devices`, `proposals`, `proposal_mapping`, `time_tracking`, `otp`, `user_photos`, `todos`, `logs`, `points`, `sessions`, `referrals`, `notificationtype`, `notification`.

### Authentication Flow
1. **Requesting OTP**: User calls `/authantication/send_otp` passing their email or mobile number (+ country_code_id). The system checks if the user exists. If yes, it generates a 6-digit OTP, stores it in the `otp` table, and sends it via Nodemailer (Email) or Twilio (SMS).
2. **Verifying OTP**: User calls `/authantication/verify_otp` passing their user ID and the OTP. Upon success, the OTP is marked as used (`is_used = 1`).
3. **Login**: User calls `/users/login` with credentials. A JWT token and a refresh token are generated using `SECRET_KEY = 'qwertyuiopasdfghjkl'`. The access token has a lifetime of **1 hour**; the refresh token has a lifetime of **7 days**. These are saved to the `users` table and returned.
4. **Guarded Requests**: Protected endpoints require the `Authorization` header with the format `Bearer {token}`.

### Authorization Flow
- Role-based authorization is enforced using NestJS Guards:
  - **`AuthGuardGuard`**: Validates the Bearer token, extracts user payload, and binds it to `request.user`. Also validates that if `userid` is present in the request (body, parameters, or query), it matches the token `id` to prevent cross-account requests.
  - **`ParentRoleGuard`**: Ensures the authenticated user has `user.role === 'P'` (Parent). If the role is anything else, access is denied.

### User Roles
- **`P`**: Parent (Allowed to manage proposals, accept/reject child requests).
- **`C`**: Child / Kid (Allowed to create proposals, request rewards, track time).

---

## AUTHENTICATION SECTION

Authentication APIs are distributed across the `authantication` controller and the `users` controller.

- **Send OTP**: `POST /authantication/send_otp`
- **Verify OTP**: `POST /authantication/verify_otp`
- **Reset Password (Forgot Passcode)**: `POST /authantication/forgot_passcode`
- **Login**: `POST /users/login`
- **Refresh Token**: `POST /users/refresh-token`

---

## API SECTION

# 1. Base Welcome Check
## Endpoint
`GET /`

## Description
AppController index route. Serves as a quick health-check to verify the server is running.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
None

## Request Payload
None

## Payload Field Description
None

## Validation Rules
None

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
None

## Business Logic
1. Request arrives.
2. AppService returns static string `'Hello World!'`.

## Happy Flow
1. Client sends GET request to root.
2. Server responds with `Hello World!`.

## Sample Success Response
```
Hello World!
```

## Possible Error Responses
- **500 Internal Server Error**: If the server fails to bootstrap.

---

# 2. Send OTP
## Endpoint
`POST /authantication/send_otp`

## Description
Generates a random 6-digit OTP code, stores it in the database with an expiration time of 1 minute, and dispatches it to the user's registered email (via Nodemailer) or mobile number (via Twilio SMS).

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "email": "child@example.com",
  "mobileno": "9876543210",
  "country_code_id": 2
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `email` | String | Optional | User registered email. Tested against validation. |
| `mobileno` | String | Optional | User mobile phone number. Checked in logic. |
| `country_code_id` | Number | Optional | ID of country code from database. Required if mobile number is provided. |

## Validation Rules
- `email`: Optional, must be valid email format.
- `mobileno`: Optional, must be string.
- `country_code_id`: Optional. Validated with `@ValidateIf(o => o.mobileno !== undefined && o.mobileno !== '')` to make it mandatory when mobile number is provided. Must be a number.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `users` (reads details to check user exists and gets `id`)
- `country_codes` (reads prefix code to prepend to mobile number)
- `otp` (writes new verification record)

## Business Logic
1. If both `email` and `mobileno` are missing, returns code `012` with description `"Either email or mobile number is required"`.
2. Generate 6-digit random code. Expiry date set to `NOW() + 1 minute`.
3. **Mobile Path**: If `mobileno` is passed, verify `country_code_id` exists. Read prefix from `country_codes` table. Look up user by mobile number. If user doesn't exist, return `012` with description `"Please enter a valid email or mobile number"`. Prepend country code and dispatch SMS via Twilio.
4. **Email Path**: If `email` is passed, lookup user by email. If user doesn't exist, return `012` with description `"Please enter a valid email or mobile number"`. Dispatch email via Nodemailer.
5. Write OTP entry to the `otp` table (`is_used = 0`, `is_expired = 0`).
6. Commit transaction and return `userid`.

## Happy Flow
1. User supplies registered email address.
2. Server verifies that the email exists in `users` table.
3. System saves OTP to database.
4. User receives email with the OTP code.
5. Success response containing `userid` returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "OTP sent successfully",
  "userid": 3
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. invalid email format).
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "message": "Either email or mobile number is required"
  }
  ```
  ```json
  {
    "resp_code": "012",
    "message": "Please select a valid country code"
  }
  ```
  ```json
  {
    "resp_code": "012",
    "message": "Please enter a valid email or mobile number"
  }
  ```

---

# 3. Verify OTP
## Endpoint
`POST /authantication/verify_otp`

## Description
Verifies that the OTP submitted by the user matches the active code registered in the database for the given user, and has not expired or already been used.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "userid": 3,
  "otp": "123456"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `userid` | Number | Yes | Database ID of the user. |
| `otp` | String | Yes | 6-digit OTP code received by user. |

## Validation Rules
- `userid`: Required, must be a number.
- `otp`: Required, must be a string.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `otp` (reads to check match, updates state)

## Business Logic
1. Connects to database via QueryRunner.
2. Query `SELECT * FROM otp WHERE userid = ? AND code = ? AND is_used = 0 AND is_expired = 0 AND expiredatetime > NOW()`.
3. If no record is found, return code `012` with description `"Invalid or expired OTP"`.
4. If found, updates OTP status: `UPDATE otp SET is_used = 1 WHERE id = ?`.
5. Returns success status code.

## Happy Flow
1. User provides valid user ID and code within 1 minute of dispatch.
2. Server matches the row in database.
3. System marks OTP as used.
4. Response returns status success code `000`.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "OTP verified successfully"
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. missing `userid` or `otp` field).
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "Invalid or expired OTP"
  }
  ```

---

# 4. Forgot Passcode (Reset Password)
## Endpoint
`POST /authantication/forgot_passcode`

## Description
Updates the password of the user account after checking that the account is registered in the database.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "email": "child@example.com",
  "new_password": "NewSecurePassword123"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `email` | String | Optional | Registered email address (Required if mobile is missing). |
| `mobileno` | String | Optional | Registered mobile phone number (Required if email is missing). |
| `country_code_id` | Number | Optional | Country code ID from DB (Required if mobile number is provided). |
| `new_password` | String | Yes | The new password to set for the account. |

## Validation Rules
- `email`: Validate if `mobileno` is not provided. Must be a valid email.
- `mobileno`: Validate if `email` is not provided. Must be a string.
- `country_code_id`: Validate if `mobileno` is provided. Must be number.
- `new_password`: Required, string, minimum length 6.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `users` (reads info to locate, updates password)
- `country_codes` (reads prefix to validate country code)
- `devices` (writes user device record details)

## Business Logic
1. Start database transaction.
2. Hash `new_password` using bcrypt with cost factor 10.
3. If `mobileno` is provided, validate `country_code_id` and query user details.
4. If `email` is provided, query user details.
5. If no user is found, return code `012` with description `"User not found"`.
6. Update user record: `UPDATE users SET password = ? WHERE id = ?`.
7. Insert device footprint into `devices` table: Model `"16 Pro"`, Type `"ios"`, App Version `"1.0.0"`, OS version `"16"`.
8. Commit transaction and return success.

## Happy Flow
1. User submits valid email address and new password (min 6 characters).
2. Database identifies the user.
3. Password is hashed and updated.
4. User device footprint is stored.
5. Transaction committed and success returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Password updated successfully"
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. password too short).
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "User not found"
  }
  ```
  ```json
  {
    "resp_code": "012",
    "message": "Please select a valid country code"
  }
  ```

---

# 5. Create User (Register)
## Endpoint
`POST /users/createUser`

## Description
Registers a new user (Parent or Kid) in the system, validates email/mobile uniqueness, creates standard mock device information, and maps parent-kid relationships if `connectionid` is provided.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "name": "Alex Kid",
  "email": "kid@example.com",
  "password": "kidSecurePassword",
  "role": "C",
  "connectionid": 1
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `name` | String | Yes | Name of the user to register. |
| `email` | String | Optional | Unique email address. Must end with `.com`. |
| `password` | String | Yes | Plaintext password (min 6 characters). |
| `mobileno` | String | Optional | Unique mobile phone number (exactly 10 digits). |
| `country_code_id` | Number | Optional | Country Code ID. Required if mobile number is provided. |
| `role` | String | Yes | User role. `'P'` for Parent, `'C'` for Child/Kid. |
| `connectionid` | Number | Optional | User ID of the connection (Parent ID if role is Kid, Kid ID if role is Parent). |

## Validation Rules
- `name`: Required, must be a string.
- `email`: Optional, must end with `.com` (regex constraint: `/\.com$/`).
- `password`: Required, string, minimum length 6.
- `mobileno`: Optional, exactly 10 digits.
- `country_code_id`: Optional (required if `mobileno` is set), must be number.
- `role`: Required, must be string.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `users` (reads info to check constraints, writes new user record)
- `country_codes` (reads prefix to validate)
- `devices` (writes default device footprint)
- `connections` (writes mapping records if `connectionid` is present)

## Business Logic
1. Start transaction.
2. If `mobileno` is provided, verify it doesn't already exist and that `country_code_id` exists.
3. If `email` is provided, verify it does not already exist in `users`.
4. If both `email` and `mobileno` are missing, reject request.
5. Hash password with bcrypt (10 rounds).
6. Insert user record into `users` table:
   `INSERT INTO users (username, email, password, role, country_code_id, mobileno, token) VALUES (?, ?, ?, ?, ?, ?, ?)`
7. Insert default user device record into `devices` table: model `"16 Pro"`, type `"android"`, appVersion `"1.0.0"`, osVersion `"16"`.
8. If `connectionid` is provided:
   - If role is Child (`'C'`), map Parent as `connectionid` and Kid as `userId` inside `connections` table.
   - If role is Parent (`'P'`), map Parent as `userId` and Kid as `connectionid` inside `connections` table.
9. Commit transaction and return new `userId`.

## Happy Flow
1. Child registers by providing name, unique email ending with `.com`, password, and their Parent's user ID as the `connectionid`.
2. Email uniqueness check passes.
3. User and default device records are successfully saved.
4. Connection mapping is inserted to database.
5. Transaction commits, returning user ID and role.

## Sample Success Response
```json
{
  "resp_code": "000",
  "message": "User created successfully ",
  "userId": 5,
  "role": "C"
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. email does not end in `.com`).
  ```json
  {
    "resp_code": 400,
    "resp_message": "Validation Failed",
    "errors": [
      "Email must end with .com"
    ]
  }
  ```
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "message": "Mobile number already exists"
  }
  ```
  ```json
  {
    "resp_code": "012",
    "message": "Email already exists"
  }
  ```

---

# 6. Login
## Endpoint
`POST /users/login`

## Description
Authenticates user using email or mobile number combined with a password. Generates and returns a JWT access token, JWT refresh token, and user profile data.

## Authentication
Not Required (Middleware `RequestMiddleware` logs this request)

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "email": "kid@example.com",
  "password": "kidSecurePassword"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `email` | String | Optional | Registered email address (Required if mobile is missing). |
| `mobileno` | String | Optional | Registered mobile phone number (Required if email is missing). |
| `country_code_id` | Number | Optional | Country code ID. Required if mobile is used. |
| `password` | String | Yes | Account password in plaintext. |

## Validation Rules
- No class validation pipe binds this controller. Relies on internal service checks:
  - If `mobileno` is provided: `country_code_id` must be provided and valid.
  - At least `email` or `mobileno` must be provided.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `users` (reads user matching login, writes updated tokens)
- `country_codes` (reads prefix to validate)
- `devices` (writes default device record)

## Business Logic
1. Start transaction.
2. Locate user:
   - If mobile is used: query user by mobile number.
   - If email is used: query user by email.
3. Compare the plaintext password against the hashed password stored in the database using bcrypt.
4. If passwords mismatch or user does not exist, return code `012` with message `"Invalid credentials"`.
5. Store a device footprint entry inside `devices` table: model `"16 Pro"`, type `"ios"`, appVersion `"1.0.0"`, osVersion `"16"`.
6. Generate access token (expires in 1 hour) and refresh token (expires in 7 days) signed with `SECRET_KEY`.
7. Update `users` table: `UPDATE users SET token = ?, refresh_token = ? WHERE id = ?`.
8. Commit transaction and return tokens and user details.

## Happy Flow
1. User sends email and password.
2. Server locates the database record, hashes match.
3. Database stores login device footprint and updates authentication tokens.
4. Server returns status `000` with tokens and user object.

## Sample Success Response
```json
{
  "resp_code": "000",
  "data": [
    {
      "id": 5,
      "role": "C",
      "password": "$2a$10$hashed..."
    }
  ],
  "token": "eyJhbGciOi...",
  "refreshToken": "eyJhbGciOi..."
}
```

## Possible Error Responses
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "message": "Invalid credentials"
  }
  ```
  ```json
  {
    "resp_code": "012",
    "message": "User not found"
  }
  ```

---

# 7. Get Country Codes
## Endpoint
`GET /users/getCountryCode`

## Description
Retrieves the list of active country codes supported by the application.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
None

## Request Payload
None

## Payload Field Description
None

## Validation Rules
None

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `country_codes` (reads active rows)

## Business Logic
1. Execute query: `SELECT id, country_name, country_code FROM country_codes WHERE is_active = 1`.
2. Return records under the `data` field.

## Happy Flow
1. Client requests country codes.
2. Server queries DB and returns lists.

## Sample Success Response
```json
{
  "data": [
    {
      "id": 1,
      "country_name": "United States",
      "country_code": "+1"
    },
    {
      "id": 2,
      "country_name": "India",
      "country_code": "+91"
    }
  ]
}
```

## Possible Error Responses
- **500 Internal Server Error**: Database connection issue.

---

# 8. Delete User
## Endpoint
`PUT /users/deleteUser/:id`

## Description
Performs a soft delete of a user account by setting the `is_deleted` column to 1.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
None

## Request Payload
None

## Payload Field Description
None

## Validation Rules
- Path parameter `id` must be passed.

## Query Parameters
None

## Path Parameters
- `id`: The database ID of the user to soft delete.

## Database Tables Used
- `users` (reads info to check exists, updates status)

## Business Logic
1. Start transaction.
2. Check if user exists and is not already deleted: `SELECT id FROM users WHERE id = ? and is_deleted = 0`.
3. If not found, return code `012` with message `"User not found"`.
4. Perform update: `UPDATE users SET is_deleted = 1 WHERE id = ?`.
5. Verify update affected rows. If 0, return `"User not deleted"`.
6. Commit transaction and return success.

## Happy Flow
1. Administrator requests PUT /users/deleteUser/5.
2. Database marks user 5 as deleted.
3. Response returns success code `000`.

## Sample Success Response
```json
{
  "resp_code": "000",
  "message": "User deleted successfully"
}
```

## Possible Error Responses
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "message": "User not found"
  }
  ```

---

# 9. Find Parent/Child Connection
## Endpoint
`POST /users/find_parent_child`

## Description
Searches the database to find parents or kids matching the provided query values (name, email, or mobile number) and matching the requested role.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "name": "Alex Kid",
  "role": "C"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `name` | String | Optional | The exact username to look up. |
| `email` | String | Optional | The exact email to look up. |
| `mobileno` | String | Optional | The exact mobile number to look up. |
| `role` | String | Yes | The target role to search: `'P'` (Parent) or `'C'` (Kid). |

## Validation Rules
- `name`: Optional, string, cannot be empty if provided.
- `email`: Optional, must be valid email format, cannot be empty if provided.
- `mobileno`: Optional, exactly 10 digits, cannot be empty if provided.
- `role`: Required, must be a string.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `users` (reads active profiles)

## Business Logic
1. Start query building on `users` table where `is_deleted = 0`.
2. Append email condition if passed, else mobile number if passed, else username if passed.
3. If none of these three fields are passed, return error `"Either email or mobile number is required"`.
4. Append role condition: `AND role = ?`.
5. Execute query and map the matched rows to clean objects containing ID, username, contact (email or mobile), and role.
6. Return success or failure response based on whether records were found.

## Happy Flow
1. Kid searches for parent by name "John Parent" and role "P".
2. Server returns database record details.
3. Success status returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Data found",
  "data": [
    {
      "id": 1,
      "username": "John Parent",
      "contact": "parent@example.com",
      "role": "P"
    }
  ]
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. mobile number is not 10 digits).
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "No data found",
    "data": []
  }
  ```

---

# 10. Refresh Token
## Endpoint
`POST /users/refresh-token`

## Description
Validates the submitted refresh token, verifies its signature, matches it to the user's stored refresh token, and returns a new access token and refresh token.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "userId": 5,
  "refreshToken": "eyJhbGciOi..."
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `userId` | Number | Yes | Database user ID requesting refresh. |
| `refreshToken` | String | Yes | Valid refresh token. |

## Validation Rules
- `userId`: Required, integer.
- `refreshToken`: Required, string.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `users` (reads token reference, writes updated tokens)

## Business Logic
1. Query user refresh token reference in `users`. If user doesn't exist, return code `012` with message `"User not found"`.
2. Compare submitted `refreshToken` with the database record. If not matching, return `"Invalid refresh token"`.
3. Call `jwt.verify(refreshToken, SECRET_KEY)`. If verification throws error (e.g. expired), return `"Refresh token expired or invalid"`.
4. Generate new short-lived access token (expires in 15 minutes) and a new refresh token (expires in 7 days).
5. Update database user record with the new tokens.
6. Return success response with new credentials.

## Happy Flow
1. Client submits active refresh token.
2. Server validates signatures and matches DB reference.
3. Server returns fresh JWT keys.

## Sample Success Response
```json
{
  "resp_code": "000",
  "message": "Token refreshed successfully",
  "token": "eyJhbGciOi...",
  "refreshToken": "eyJhbGciOi...",
  "userId": 5,
  "role": "C"
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. missing `userId`).
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "message": "Invalid refresh token"
  }
  ```

---

# 11. Upload Photo
## Endpoint
`POST /users/upload-photo`

## Description
Uploads a profile picture for the user. Accepts a file attachment via `multipart/form-data` and writes the binary content into the database.

## Authentication
Not Required (Middleware logs execution)

## Authorization
Required Roles: None

## Headers
- `Content-Type: multipart/form-data`

## Request Payload
`multipart/form-data` fields:
- `userId`: `5` (Number)
- `photo`: `[file binary data]`

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `userId` | Number | Yes | ID of the user owner. |
| `photo` | Binary | Yes | File input containing the image (Interpreted by Multer memory storage). |

## Validation Rules
- `userId` must be present.
- `photo` must be a valid file.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `users` (reads info to check user exists and active)
- `user_photos` (writes binary image blob record)

## Business Logic
1. Check if `file` object is present. If missing, return code `400` with message `"No image provided"`.
2. Start transaction.
3. Check if user exists: `SELECT id FROM users WHERE id = ? AND is_deleted = 0`. If user is missing, return code `404` with message `"User not found"`.
4. Save binary buffer into the database: `INSERT INTO user_photos (user_id, photo) VALUES (?, ?)`.
5. Commit transaction.

## Happy Flow
1. Client submits user ID and a valid picture file.
2. Server verifies user.
3. Image buffer is saved.
4. Response returns status `200` with success message.

## Sample Success Response
```json
{
  "resp_code": 200,
  "message": "Photo uploaded successfully"
}
```

## Possible Error Responses
- **400 Bad Request / Error Response**:
  ```json
  {
    "resp_code": 400,
    "message": "No image provided"
  }
  ```
- **404 Not Found**:
  ```json
  {
    "resp_code": 404,
    "message": "User not found"
  }
  ```

---

# 12. Get User Photos
## Endpoint
`POST /users/photos`

## Description
Returns a paginated list of user photos converted to base64 strings.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "page": 1,
  "limit": 6
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `page` | Number | Optional | Page index (default: 1). |
| `limit` | Number | Optional | Number of items per page (default: 6). |

## Validation Rules
- `page`: Optional, integer, minimum 1.
- `limit`: Optional, integer, minimum 1.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `user_photos` (reads paginated items, reads total count)

## Business Logic
1. Calculate pagination parameters: `offset = (page - 1) * limit`.
2. Execute concurrent queries:
   - `SELECT id, photo FROM user_photos ORDER BY created_at DESC LIMIT ? OFFSET ?`
   - `SELECT COUNT(*) as count FROM user_photos`
3. Map array of photo items, converting photo binary buffer into a base64 encoded string: `data:image/jpeg;base64,{base64_string}`.
4. Return formatted array with pagination statistics.

## Happy Flow
1. User requests page 1.
2. Server retrieves photos, parses to base64, and counts total files.
3. Paginated details returned.

## Sample Success Response
```json
{
  "resp_code": 200,
  "data": [
    {
      "id": 1,
      "image": "data:image/jpeg;base64,/9j/4AAQSkZJRgABA..."
    }
  ],
  "pagination": {
    "total": 1,
    "page": 1,
    "limit": 6,
    "totalPages": 1
  }
}
```

## Possible Error Responses
- **500 Internal Server Error**:
  ```json
  {
    "resp_code": 500,
    "message": "Failed to fetch photos"
  }
  ```

---

# 13. Create Proposal
## Endpoint
`POST /proposals/create`

## Description
Enables a Kid (Child) to submit a proposal task. The application validates schedule bounds, verifies that the user is connected to a parent, checks date availability, automatically calculates total target time and break limits, and links the proposal in parent maps.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "proposal_name": "Read Book",
  "reward_id": 1,
  "start_datetime": "2026-06-08T09:00:00.000Z",
  "end_datetime": "2026-06-08T10:00:00.000Z",
  "status": "pending",
  "userid": 5
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `proposal_name` | String | Yes | Name of the proposal activity. |
| `reward_id` | Number | Optional | ID of the pre-configured admin reward selected. |
| `reward_name` | String | Optional | Custom reward name if no configured reward is selected. |
| `start_datetime`| String | Yes | ISO Date string. Must be future timestamp. |
| `end_datetime` | String | Yes | ISO Date string. Must be greater than start_datetime. |
| `status` | String | Optional | Initial status: `'pending'`, `'completed'`, or `'ongoing'`. |
| `userid` | Number | Yes | User ID of the Kid sending proposal. |

## Validation Rules
- `proposal_name`: Required, must be a string.
- `reward_id`: Optional, must be integer if provided.
- `reward_name`: Optional, must be string.
- `start_datetime`: Required, must be valid ISO Date.
- `end_datetime`: Required, must be valid ISO Date.
- `status`: Optional, enum value constraint: `['pending', 'completed', 'ongoing']`.
- `userid`: Required, must be integer.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `connections` (reads active parent connection mapping)
- `custome_rewards` (writes custom reward details if no `reward_id` is supplied)
- `proposals` (reads overlap checks, writes new proposal details)
- `proposal_mapping` (writes parent connection mapping logs)

## Business Logic
1. Start transaction.
2. Validate dates:
   - `start_datetime` must be a future time. If past, return `"Start datetime cannot be in the past"`.
   - `end_datetime` must be greater than `start_datetime`. If not, return `"Invalid date range"`.
3. Retrieve Kid's Parent ID from connection mapping table where `status = 1`. If no connection, return `"Parent not found"`.
4. Handle Reward Type:
   - If `reward_id` is missing and `reward_name` is present, insert new custom reward footprint: `INSERT INTO custome_rewards (reward_name, reward_icon, userid) VALUES (?, 'default_icon.png', ?)`. The new reward ID is used, and type sets to `'custom'`.
   - Otherwise, default reward ID is used, and type sets to `'admin'`.
5. Calculate time thresholds in seconds:
   - `minomp_time = (end_datetime - start_datetime) / 1000`.
   - `break_time = minomp_time * 0.3` (allocated break budget is 30% of total target execution time).
6. Check for overlaps: Query if there are active proposals overlapping user's requested date block. If exists, return `"Proposal already exists between the given dates"`.
7. Write proposal details into the `proposals` table.
8. Write connection proposal record into `proposal_mapping` table with status `'pending'` mapping Kid, Parent, and Proposal ID.
9. Commit transaction.

## Happy Flow
1. Kid submits a proposal with future start/end time and links it to an admin reward.
2. Verification passes, parent mapping exists, and time limits are computed.
3. System saves proposal and proposal connection mapping.
4. Transaction commits, returning success code `000` with the calculated timings.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Proposal created successfully",
  "userid": 5,
  "proposal_id": 12,
  "proposal_name": "Read Book",
  "parent_id": 1,
  "reward_id": 1,
  "minomp_time": 3600,
  "break_time": 1080
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. invalid date formats).
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "message": "Start datetime cannot be in the past"
  }
  ```
  ```json
  {
    "resp_code": "012",
    "message": "Parent not found"
  }
  ```
  ```json
  {
    "resp_code": "012",
    "message": "Proposal already exists between the given dates"
  }
  ```

---

# 14. Get Rewards List
## Endpoint
`GET /proposals/getRewards`

## Description
Returns the combined list of default admin rewards and custom rewards created by/for the specific user.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
None

## Query Parameters
| Parameter | Type | Required | Description |
| --------- | ---- | -------- | ----------- |
| `userid` | Number | Yes | User ID requesting rewards list. |

## Validation Rules
- `userid` query parameter is required and must be a number.

## Path Parameters
None

## Database Tables Used
- `rewards` (reads active admin items)
- `custome_rewards` (reads user custom items)

## Business Logic
1. Start transaction.
2. Execute query:
   `SELECT reward_name, reward_icon FROM rewards UNION ALL SELECT reward_name, reward_icon AS reward_icon FROM custome_rewards WHERE userid = ?`
3. Commit transaction and return results.

## Happy Flow
1. Kid requests active rewards passing their user ID.
2. Server executes union query and lists admin + custom rewards.
3. Success status returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Rewards fetched successfully",
  "rewards": [
    {
      "reward_name": "1 Hour Screen Time",
      "reward_icon": "screen_time.png"
    },
    {
      "reward_name": "Play Roblox",
      "reward_icon": "default_icon.png"
    }
  ]
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. missing `userid` query parameter).
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "Something went wrong"
  }
  ```

---

# 15. Get Proposal List
## Endpoint
`POST /proposals/proposal_list`

## Description
Retrieves a paginated list of proposals associated with a user, resolving reward names/icons depending on whether they are admin-assigned or custom-added.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "userid": 5,
  "role": "C",
  "page": 1,
  "rows": 10,
  "proposal_status": "pending"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `userid` | Number | Yes | User ID owner of proposals. |
| `role` | String | Yes | Role of the user requesting list. |
| `page` | Number | Yes | Page index to retrieve. |
| `rows` | Number | Yes | Number of items per page. |
| `proposal_status`| String| Optional | Filter by status (`'pending'`, `'ongoing'`, `'completed'`). |

## Validation Rules
- `page`: Required, must be integer.
- `rows`: Required, must be integer.
- `userid`: Required, must be integer.
- `role`: Required, must be string.
- `proposal_status`: Optional, must be string.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `proposals` (reads metadata, filtered status)
- `users` (reads author name)
- `rewards` (reads admin reward data)
- `custome_rewards` (reads custom reward data)

## Business Logic
1. Calculate page offset: `offset = (page - 1) * rows`.
2. Construct dynamic SQL joining `proposals` with `users`, `rewards` and `custome_rewards` based on `reward_type`.
3. Resolve icons: if `reward_type === 'custom'`, read from custom table. Otherwise read from standard table.
4. Execute query. Return results under `data`.

## Happy Flow
1. Kid requests proposal list.
2. Server retrieves paginated items.
3. Response details returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Success",
  "data": [
    {
      "proposal_id": 12,
      "proposal_name": "Read Book",
      "reward_name": "1 Hour Screen Time",
      "reward_icon": "screen_time.png",
      "reward_received_status": 0,
      "proposal_status": "pending",
      "start_datetime": "2026-06-08T09:00:00.000Z",
      "end_datetime": "2026-06-08T10:00:00.000Z",
      "createdby": "Alex Kid"
    }
  ]
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. missing pagination fields).

---

# 16. Edit Proposal
## Endpoint
`PUT /proposals/edit_proposal`

## Description
Enables updating of proposal details (name, start/end dates) only if the proposal status is still `'pending'`.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "proposal_id": 12,
  "userid": 5,
  "proposal_name": "Read Book Updated",
  "start_datetime": "2026-06-08T09:30:00.000Z",
  "end_datetime": "2026-06-08T10:30:00.000Z"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `proposal_id` | Number | Yes | ID of the proposal to update. |
| `userid` | Number | Yes | User ID of the owner Kid. |
| `proposal_name` | String | Optional | Updated proposal name. |
| `start_datetime`| String | Optional | Updated ISO date. Must be future. |
| `end_datetime` | String | Optional | Updated ISO date. Must be greater than start. |

## Validation Rules
- `proposal_id`: Required, integer.
- `userid`: Required, integer.
- `proposal_name`: Optional, string.
- `start_datetime`: Optional, ISO Date string.
- `end_datetime`: Optional, ISO Date string.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `proposals` (reads current status, updates details)

## Business Logic
1. Start transaction.
2. Query validation check: Ensure proposal matching `proposal_id` and `userid` exists, is NOT deleted, and status is `'pending'`. If missing, return code `012` with message `"Proposal not found or cannot be edited"`.
3. Verify new dates are valid (start is future, end > start). If validation fails, return date errors.
4. Verify no conflicting proposals exist for same user within the new timeframe. If overlap exists, return `"Proposal already exists between the given dates"`.
5. Update columns: `UPDATE proposals SET proposal_name = ?, start_datetime = ?, end_datetime = ?, updated_date = NOW() WHERE id = ?`.
6. Commit transaction.

## Happy Flow
1. Kid edits pending proposal name and times to later slots.
2. Server verifies proposal is pending and date rules pass.
3. System saves changes.
4. Success returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Success"
}
```

## Possible Error Responses
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "Proposal not found or cannot be edited"
  }
  ```

---

# 17. Delete Proposal
## Endpoint
`PUT /proposals/delete_proposal`

## Description
Performs a soft delete of a proposal by updating its `is_deleted` column to 1, allowed only if the proposal status is `'pending'`.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "userid": 5,
  "proposal_id": 12
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `userid` | Number | Yes | User ID of the owner. |
| `proposal_id` | Number | Yes | Database ID of target proposal. |

## Validation Rules
- `userid`: Required, integer.
- `proposal_id`: Required, integer.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `proposals` (reads status, updates flag)

## Business Logic
1. Start transaction.
2. Verify proposal exists, matches user, is not deleted, and status is `'pending'`. If not, return `"Proposal not found or cannot be deleted"`.
3. Update database: `UPDATE proposals SET is_deleted = 1 WHERE id = ?`.
4. Commit transaction and return success.

## Happy Flow
1. Child requests deletion of pending proposal.
2. Server updates `is_deleted` flag to 1.
3. Success status returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Success"
}
```

## Possible Error Responses
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "Proposal not found or cannot be deleted"
  }
  ```

---

# 18. Accept/Reject Proposal
## Endpoint
`PUT /proposals/accept-reject`

## Description
Enables a Parent to accept or reject a child's pending proposal. This endpoint updates status inside both `proposals` and `proposal_mapping` tables.

## Authentication
Required (Requires valid Authorization token header)

## Authorization
Required Roles: `'P'` (Parent only, enforced via `ParentRoleGuard`).

## Headers
- `Authorization: Bearer {token}`
- `Content-Type: application/json`

## Request Payload
```json
{
  "userid": 1,
  "proposal_id": 12,
  "proposal_status": "accepted"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `userid` | Number | Yes | ID of the Parent authorizing update. |
| `proposal_id` | Number | Yes | Database ID of the target proposal. |
| `proposal_status`| String| Yes | Result status: `'accepted'` or `'rejected'`. |

## Validation Rules
- `userid`: Required, must be integer.
- `proposal_id`: Required, must be integer.
- `proposal_status`: Required, enum: `['accepted', 'rejected']`.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `proposals` (reads metadata, updates status)
- `proposal_mapping` (reads parent authorization link, updates status)

## Business Logic
1. Authenticated user profile read by guard. Checks that `user.role === 'P'`. If not, returns 403 Forbidden.
2. Verify that parent `userid` matches the parent linked in `proposal_mapping` for this `proposal_id`, and proposal is active. If mapping doesn't exist, return `"Proposal not found or already deleted"`.
3. Start transaction.
4. Update proposal status: `UPDATE proposals SET status = ? WHERE id = ?` (uses `proposal_status` value).
5. Update mapping status: `UPDATE proposal_mapping SET status = ? WHERE proposal_id = ? AND parent_id = ?`.
6. Commit transaction and return success.

## Happy Flow
1. Parent logs in, receives token.
2. Parent sends PUT request with Bearer token, parent ID, proposal ID, and `"accepted"`.
3. Guards verify token and parent role.
4. Database updates status tables.
5. Success returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Proposal accepted successfully",
  "proposal_sender_id": 5,
  "proposal_id": 12,
  "proposal_status": "accepted"
}
```

## Possible Error Responses
- **401 Unauthorized**: Header token missing or invalid.
- **403 Forbidden**: Authenticated user is not a Parent.
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "Proposal not found or already deleted"
  }
  ```

---

# 19. Update Reward Received Status
## Endpoint
`PUT /proposals/reward-received-status`

## Description
Updates the reward collection state (`is_received_reward`) for proposals that have successfully reached `'completed'` status.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "userid": 5,
  "proposal_id": 12,
  "reward_received_status": 1
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `userid` | Number | Yes | User ID of the owner. |
| `proposal_id` | Number | Yes | Database ID of the target proposal. |
| `reward_received_status`| Number| Yes | Collection status: `0` (not received) or `1` (received). |

## Validation Rules
- `userid`: Required, must be integer.
- `proposal_id`: Required, must be integer.
- `reward_received_status`: Required, enum: `[0, 1]`.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `proposals` (reads status validation, updates flag)

## Business Logic
1. Start transaction.
2. Verify proposal exists, belongs to user, is not deleted, and status is `'completed'`. If not eligible, return `"Proposal not found or not eligible for reward update"`.
3. Update proposal status: `UPDATE proposals SET is_received_reward = ? WHERE id = ?`.
4. Commit transaction and return success.

## Happy Flow
1. Child completes a proposal activity and parent issues reward.
2. User updates status flag to 1.
3. DB updates column and returns success.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Success",
  "proposal_id": 12,
  "reward_received_status": 1
}
```

## Possible Error Responses
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "Proposal not found or not eligible for reward update"
  }
  ```

---

# 20. Get Proposal Detail
## Endpoint
`POST /proposals/getProposalDetail`

## Description
Retrieves the complete detail block for a specific proposal.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "proposal_id": 12,
  "status": "pending"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `proposal_id` | Number | Yes | Database ID of the target proposal. |
| `status` | String | Yes | Filter status string. |

## Validation Rules
- `proposal_id`: Required, integer.
- `status`: Required, string.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `proposals` (reads metadata)
- `rewards` (reads admin reward data)
- `custome_rewards` (reads custom reward data)
- `users` (reads author name)

## Business Logic
1. Query database joining tables.
2. Map custom or admin rewards and name details.
3. If no matching proposal exists, return code `404` with `"Proposal not found"`.
4. Return details.

## Happy Flow
1. Client requests detail passing active proposal ID and status.
2. Server queries DB and returns details object.

## Sample Success Response
```json
{
  "resp_code": 200,
  "resp_message": "Proposal details fetched successfully",
  "data": {
    "proposal_name": "Read Book",
    "reward_name": "1 Hour Screen Time",
    "reward_icon": "screen_time.png",
    "reward_received_status": 0,
    "proposal_status": "pending",
    "start_datetime": "2026-06-08T09:00:00.000Z",
    "end_datetime": "2026-06-08T10:00:00.000Z",
    "createdby": "Alex Kid"
  }
}
```

## Possible Error Responses
- **404 Not Found**:
  ```json
  {
    "resp_code": 404,
    "resp_message": "Proposal not found"
  }
  ```

---

# 21. Track Time
## Endpoint
`POST /proposals/time-track`

## Description
Tracks task completion increments for a Kid's `'ongoing'` proposal. Measures duration, tracks break time spent between intervals, updates time tracking logs, and automatically completes the proposal when the goal target time is reached.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "proposal_id": 12,
  "userid": 5,
  "start_datetime": "2026-06-08T09:00:00.000Z",
  "end_datetime": "2026-06-08T09:15:00.000Z"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `proposal_id` | Number | Yes | Database ID of the ongoing proposal. |
| `userid` | Number | Yes | Owner kid's user ID. |
| `start_datetime`| String | Yes | ISO datetime of interval start. |
| `end_datetime` | String | Yes | ISO datetime of interval end. |

## Validation Rules
- `proposal_id`: Required, integer.
- `userid`: Required, integer.
- `start_datetime`: Required, valid ISO date string.
- `end_datetime`: Required, valid ISO date string.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `proposals` (reads targets and status, updates status to completed)
- `time_tracking` (reads last end time, writes interval session data)

## Business Logic
1. Start transaction.
2. Read target timings: `SELECT minomp_time, break_time FROM proposals WHERE id = ? AND user_id = ? AND status = 'ongoing' AND is_deleted = 0`.
3. If no matching proposal exists in `'ongoing'` status, return `"Proposal not found or not in ongoing status"`.
4. Calculate duration: `spent_time = end_datetime - start_datetime` (in seconds). Reject if negative or zero.
5. Compute break budget:
   - Query last interval session: `SELECT end_time FROM time_tracking WHERE proposal_id = ? ORDER BY end_time DESC LIMIT 1`.
   - If a previous session exists, calculate break duration: `used_breaktime = current_start_time - last_end_time`.
   - If `used_breaktime > break_time` limit, return `"Break time exceeded allowed limit"`.
6. Insert track log: `INSERT INTO time_tracking (proposal_id, start_time, end_time, break_time_used, spent_time, used_breaktime, create_date, updated_date) VALUES (?, ?, ?, ?, ?, ?, NOW(), NOW())`.
7. Compute total accumulated progress: `SELECT SUM(spent_time) AS total_spent FROM time_tracking WHERE proposal_id = ?`.
8. Calculate remaining target time: `remaining_time_to_spend = minomp_time - total_spent_time`.
9. If `remaining_time_to_spend <= 0`:
   - Update proposal status to completed: `UPDATE proposals SET status = 'completed', end_datetime = NOW() WHERE id = ?`.
10. Commit transaction.

## Happy Flow
1. Kid activates timer and completes a 15-minute interval.
2. Server calculates progress, checks break limit, and records data.
3. Success returned with remaining target time.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Time tracking updated successfully",
  "remaining_time_to_spend": 2700,
  "break_time": 1080,
  "userid": 5,
  "proposal_id": 12,
  "proposal_status": "ongoing"
}
```

## Possible Error Responses
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "Proposal not found or not in ongoing status"
  }
  ```
  ```json
  {
    "resp_code": "012",
    "resp_message": "Break time exceeded allowed limit"
  }
  ```

---

# 22. Create Todo
## Endpoint
`POST /todos`

## Description
Creates a new task in the global todo list.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "title": "Clean Bedroom",
  "description": "Put clothes away and sweep floors."
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `title` | String | Yes | Title of the todo item. |
| `description` | String | Optional | Detail description. Defaults to empty string. |
| `completed` | Boolean| Optional | Status flag. Defaults to false. |

## Validation Rules
- `title`: Required, must be a string.
- `description`: Optional, must be a string.
- `completed`: Optional, must be a boolean.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `todos` (writes new record)

## Business Logic
1. Start query runner transaction via helper `QueryService`.
2. Insert new todo: `INSERT INTO todos (title, description, completed) VALUES (?, ?, ?)`.
3. Return success response.

## Happy Flow
1. User posts title.
2. DB creates record.
3. Success returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Success"
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. title is empty).

---

# 23. Get Todos List
## Endpoint
`POST /todos/list`

## Description
Retrieves a paginated list of todo records.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "page": 1,
  "limit": 10
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `page` | Number | Optional | Current page index (default: 1). |
| `limit` | Number | Optional | Limit size per page (default: 10). |

## Validation Rules
- `page`: Optional, integer, min 1.
- `limit`: Optional, integer, min 1.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
- `todos` (reads active rows, reads count)

## Business Logic
1. Calculate pagination offset.
2. Query data:
   - `SELECT * FROM todos ORDER BY created_at DESC LIMIT ? OFFSET ?`
   - `SELECT COUNT(*) as count FROM todos`
3. Map completed status to Boolean.
4. Return paginated dataset.

## Happy Flow
1. Client requests list.
2. Server returns rows and total statistics.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Success",
  "data": [
    {
      "id": 1,
      "title": "Clean Bedroom",
      "description": "Put clothes away",
      "completed": false,
      "created_at": "2026-06-08T08:00:00.000Z"
    }
  ],
  "pagination": {
    "total": 1,
    "page": 1,
    "limit": 10,
    "totalPages": 1
  }
}
```

## Possible Error Responses
- **500 Internal Server Error**: Database connection issue.

---

# 24. Update Todo
## Endpoint
`PATCH /todos/:id`

## Description
Updates the content or completion status of an existing todo item.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "completed": true
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `title` | String | Optional | Updated title. |
| `description` | String | Optional | Updated description. |
| `completed` | Boolean| Optional | Updated completed flag. |

## Validation Rules
- `title`: Optional, string.
- `description`: Optional, string.
- `completed`: Optional, boolean.

## Query Parameters
None

## Path Parameters
- `id`: Database ID of target todo.

## Database Tables Used
- `todos` (updates matching ID)

## Business Logic
1. Start transaction.
2. Dynamically construct SQL statement containing passed fields (title, description, or completed).
3. Append parameter values and execute update against matching ID.
4. Commit transaction.

## Happy Flow
1. User updates todo completion to true.
2. DB updates status code.
3. Success returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Success"
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed or invalid ID format.

---

# 25. Delete Todo
## Endpoint
`DELETE /todos/:id`

## Description
Deletes a todo item from the database.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
None

## Request Payload
None

## Payload Field Description
None

## Validation Rules
- Path parameter `id` is required.

## Query Parameters
None

## Path Parameters
- `id`: Database ID of the target todo to remove.

## Database Tables Used
- `todos` (deletes row)

## Business Logic
1. Start transaction.
2. Execute query: `DELETE FROM todos WHERE id = ?`.
3. Commit transaction.

## Happy Flow
1. Client requests DELETE /todos/1.
2. Row removed.
3. Success returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Success"
}
```

## Possible Error Responses
- **500 Internal Server Error**: Database issue.

---

# 26. Send Push Notification
## Endpoint
`POST /notifications/send`

## Description
Dispatches a push notification via Firebase Cloud Messaging (FCM) using high priority properties for Android and APNS sound configurations for iOS.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "token": "firebase_fcm_token_string",
  "title": "Task Alert",
  "body": "Your proposal has been accepted!"
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `token` | String | Yes | Target device's registered Firebase FCM token. |
| `title` | String | Yes | Header title of notification message. |
| `body` | String | Yes | Content body. |

## Validation Rules
- `token`: Required, must be a string.
- `title`: Required, must be a string.
- `body`: Required, must be a string.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
None (interacts directly with Firebase Messaging SDK API)

## Business Logic
1. FirebaseService initializes using credentials in `serviceAccountKey.json`.
2. Construct FCM payload containing token, high priority configurations, and default sound settings.
3. Call `firebaseApp.messaging().send(message)`.
4. Return success details.

## Happy Flow
1. Server receives push request payload.
2. Server dispatches message to FCM.
3. Success response returned.

## Sample Success Response
```json
{
  "resp_code": "000",
  "resp_message": "Success",
  "data": [
    {
      "title": "Task Alert",
      "message": "Your proposal has been accepted!"
    }
  ]
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. missing fields).
- **200 Error Response (Failed)**:
  ```json
  {
    "resp_code": "012",
    "resp_message": "Failed",
    "Errormsg": {
      "message": "FCM server returned error..."
    }
  }
  ```

---

# 27. Configure Mail Cron
## Endpoint
`POST /cron/config`

## Description
Configures the recipient emails, subject, and body templates for the background mail cron scheduler job. If enabled, starts the cron task scheduler (running every 2 minutes); otherwise, stops it.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "recipients": ["user@example.com"],
  "subject": "System Status Alert",
  "text": "The scheduler is running.",
  "html": "<p>The scheduler is running.</p>",
  "enabled": true
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `recipients` | Array | Yes | Unique array of recipient email strings. |
| `subject` | String | Yes | Subject string. |
| `text` | String | Yes | Plaintext message contents. |
| `html` | String | Optional | HTML message contents. |
| `enabled` | Boolean| Optional | Toggles background scheduler start/stop. |

## Validation Rules
- `recipients`: Required, must be array containing unique, valid email format strings.
- `subject`: Required, string.
- `text`: Required, string.
- `html`: Optional, string.
- `enabled`: Optional, boolean.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
None (persisted in application memory)

## Business Logic
1. Save config details to local service memory reference.
2. If `enabled === true`:
   - Create or access active cron job `'mail-cron'`.
   - Set cron interval expression to run every 2 minutes (`'*/2 * * * *'`).
   - Start job scheduler.
3. If `enabled === false`:
   - Check if `'mail-cron'` job is running; stop and deregister it.
4. Return saved configuration.

## Happy Flow
1. Admin configure report settings.
2. Scheduler starts running every 2 minutes.
3. Success returned.

## Sample Success Response
```json
{
  "status": "ok",
  "message": "Cron config saved",
  "data": {
    "recipients": [
      "user@example.com"
    ],
    "subject": "System Status Alert",
    "text": "The scheduler is running.",
    "html": "<p>The scheduler is running.</p>",
    "enabled": true
  }
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. invalid recipient emails).

---

# 28. Retrieve Mail Cron Configuration
## Endpoint
`GET /cron/config`

## Description
Retrieves the active cron memory configuration.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
None

## Request Payload
None

## Payload Field Description
None

## Validation Rules
None

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
None

## Business Logic
1. Read saved config memory reference.
2. Return status and values.

## Happy Flow
1. Request details.
2. Server returns saved values.

## Sample Success Response
```json
{
  "status": "ok",
  "data": {
    "recipients": [
      "user@example.com"
    ],
    "subject": "System Status Alert",
    "text": "The scheduler is running.",
    "html": "<p>The scheduler is running.</p>",
    "enabled": true
  }
}
```

---

# 29. Trigger Cron Dispatch Manually
## Endpoint
`POST /cron/send-now`

## Description
Immediately executes the email dispatch cycle using current memory configurations, bypassing the 2-minute interval clock.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
None

## Request Payload
None

## Payload Field Description
None

## Validation Rules
None

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
None

## Business Logic
1. Check if config exists in memory. If missing, throw BAD_REQUEST exception `"Cron mail configuration not set"`.
2. Loop recipients array.
3. Send email to each recipient using `MailService` wrapper.
4. Return status ok.

## Happy Flow
1. Admin triggers manually.
2. System immediately dispatches email notifications.
3. Response ok.

## Sample Success Response
```json
{
  "status": "ok",
  "message": "Send triggered"
}
```

## Possible Error Responses
- **400 Bad Request**: Config missing.
  ```json
  {
    "statusCode": 400,
    "message": "Cron mail configuration not set",
    "error": "Bad Request"
  }
  ```

---

# 30. Toggle Cron Schedule State
## Endpoint
`POST /cron/enable`

## Description
Manually start or stop the execution clock of the mail cron scheduler job.

## Authentication
Not Required

## Authorization
Required Roles: None

## Headers
- `Content-Type: application/json`

## Request Payload
```json
{
  "enabled": true
}
```

## Payload Field Description
| Field | Type | Required | Description |
| ----- | ---- | -------- | ----------- |
| `enabled` | Boolean| Yes | Status parameter to toggle. |

## Validation Rules
- `enabled`: Required, must be a boolean.

## Query Parameters
None

## Path Parameters
None

## Database Tables Used
None

## Business Logic
1. If `enabled === true`, start background scheduler `'mail-cron'` running every 2 minutes.
2. If `enabled === false`, stop background scheduler and clear registration.
3. Return status.

## Happy Flow
1. Admin starts scheduler.
2. Success response returned.

## Sample Success Response
```json
{
  "status": "ok",
  "enabled": true
}
```

## Possible Error Responses
- **400 Bad Request**: Validation failed (e.g. missing `enabled` boolean).

---

## POSTMAN SECTION

Use this list of endpoints, payloads, headers, and expected response blocks to configure your Postman requests.

### Postman variables recommendation
We recommend configuring a Postman Environment containing:
- `baseUrl`: `http://localhost:3367` (or matching port)
- `token`: JWT access token value returned by login API

---

### 1. Get Country Codes
- **Method**: `GET`
- **URL**: `{{baseUrl}}/users/getCountryCode`
- **Headers**: None
- **Payload**: None (Body: None)
- **Expected Response**:
  ```json
  {
    "data": [
      { "id": 1, "country_name": "United States", "country_code": "+1" },
      { "id": 2, "country_name": "India", "country_code": "+91" }
    ]
  }
  ```

### 2. Register User (Parent)
- **Method**: `POST`
- **URL**: `{{baseUrl}}/users/createUser`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "name": "Jane Parent",
    "email": "parent@example.com",
    "password": "parentPassword123",
    "role": "P"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "message": "User created successfully ",
    "userId": 1,
    "role": "P"
  }
  ```

### 3. Register User (Child / Kid)
- **Method**: `POST`
- **URL**: `{{baseUrl}}/users/createUser`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "name": "Alex Kid",
    "email": "kid@example.com",
    "password": "kidPassword123",
    "role": "C",
    "connectionid": 1
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "message": "User created successfully ",
    "userId": 2,
    "role": "C"
  }
  ```

### 4. Send OTP (Mobile / Email)
- **Method**: `POST`
- **URL**: `{{baseUrl}}/authantication/send_otp`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "email": "parent@example.com"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "OTP sent successfully",
    "userid": 1
  }
  ```

### 5. Verify OTP
- **Method**: `POST`
- **URL**: `{{baseUrl}}/authantication/verify_otp`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "userid": 1,
    "otp": "123456"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "OTP verified successfully"
  }
  ```

### 6. Reset Password (Forgot Passcode)
- **Method**: `POST`
- **URL**: `{{baseUrl}}/authantication/forgot_passcode`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "email": "parent@example.com",
    "new_password": "NewSecurePassword123"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Password updated successfully"
  }
  ```

### 7. User Login
- **Method**: `POST`
- **URL**: `{{baseUrl}}/users/login`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "email": "parent@example.com",
    "password": "NewSecurePassword123"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "data": [
      {
        "id": 1,
        "role": "P"
      }
    ],
    "token": "eyJhbGciOi...",
    "refreshToken": "eyJhbGciOi..."
  }
  ```

### 8. Find parent/kid connections
- **Method**: `POST`
- **URL**: `{{baseUrl}}/users/find_parent_child`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "email": "kid@example.com",
    "role": "C"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Data found",
    "data": [
      {
        "id": 2,
        "username": "Alex Kid",
        "contact": "kid@example.com",
        "role": "C"
      }
    ]
  }
  ```

### 9. Refresh Access Token
- **Method**: `POST`
- **URL**: `{{baseUrl}}/users/refresh-token`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "userId": 1,
    "refreshToken": "eyJhbGciOi..."
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "message": "Token refreshed successfully",
    "token": "eyJhbGciOi...",
    "refreshToken": "eyJhbGciOi...",
    "userId": 1,
    "role": "P"
  }
  ```

### 10. Upload Profile Picture
- **Method**: `POST`
- **URL**: `{{baseUrl}}/users/upload-photo`
- **Headers**:
  - `Content-Type: multipart/form-data`
- **Payload** (Form Data):
  - `userId`: `2`
  - `photo`: `[Select file attachment]`
- **Expected Response**:
  ```json
  {
    "resp_code": 200,
    "message": "Photo uploaded successfully"
  }
  ```

### 11. Retrieve Base64 photos list
- **Method**: `POST`
- **URL**: `{{baseUrl}}/users/photos`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "page": 1,
    "limit": 6
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": 200,
    "data": [
      {
        "id": 1,
        "image": "data:image/jpeg;base64,/9j/4AAQ..."
      }
    ],
    "pagination": {
      "total": 1,
      "page": 1,
      "limit": 6,
      "totalPages": 1
    }
  }
  ```

### 12. Soft Delete User Account
- **Method**: `PUT`
- **URL**: `{{baseUrl}}/users/deleteUser/5`
- **Headers**: None
- **Payload**: None
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "message": "User deleted successfully"
  }
  ```

### 13. Create Proposal
- **Method**: `POST`
- **URL**: `{{baseUrl}}/proposals/create`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "proposal_name": "Read Book",
    "reward_id": 1,
    "start_datetime": "2026-06-08T09:00:00.000Z",
    "end_datetime": "2026-06-08T10:00:00.000Z",
    "status": "pending",
    "userid": 2
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Proposal created successfully",
    "userid": 2,
    "proposal_id": 12,
    "proposal_name": "Read Book",
    "parent_id": 1,
    "reward_id": 1,
    "minomp_time": 3600,
    "break_time": 1080
  }
  ```

### 14. Get Rewards list
- **Method**: `GET`
- **URL**: `{{baseUrl}}/proposals/getRewards?userid=2`
- **Headers**: None
- **Payload**: None
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Rewards fetched successfully",
    "rewards": [
      {
        "reward_name": "1 Hour Screen Time",
        "reward_icon": "screen_time.png"
      }
    ]
  }
  ```

### 15. Get Proposals List
- **Method**: `POST`
- **URL**: `{{baseUrl}}/proposals/proposal_list`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "userid": 2,
    "role": "C",
    "page": 1,
    "rows": 10,
    "proposal_status": "pending"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Success",
    "data": [
      {
        "proposal_id": 12,
        "proposal_name": "Read Book",
        "reward_name": "1 Hour Screen Time",
        "reward_icon": "screen_time.png",
        "reward_received_status": 0,
        "proposal_status": "pending",
        "start_datetime": "2026-06-08T09:00:00.000Z",
        "end_datetime": "2026-06-08T10:00:00.000Z",
        "createdby": "Alex Kid"
      }
    ]
  }
  ```

### 16. Edit Proposal
- **Method**: `PUT`
- **URL**: `{{baseUrl}}/proposals/edit_proposal`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "proposal_id": 12,
    "userid": 2,
    "proposal_name": "Read Book Version 2",
    "start_datetime": "2026-06-08T10:00:00.000Z",
    "end_datetime": "2026-06-08T11:00:00.000Z"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Success"
  }
  ```

### 17. Delete Proposal
- **Method**: `PUT`
- **URL**: `{{baseUrl}}/proposals/delete_proposal`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "userid": 2,
    "proposal_id": 12
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Success"
  }
  ```

### 18. Accept/Reject Proposal (Parent Guarded)
- **Method**: `PUT`
- **URL**: `{{baseUrl}}/proposals/accept-reject`
- **Headers**:
  - `Authorization: Bearer {{token}}` (Parent access token)
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "userid": 1,
    "proposal_id": 12,
    "proposal_status": "accepted"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Proposal accepted successfully",
    "proposal_sender_id": 2,
    "proposal_id": 12,
    "proposal_status": "accepted"
  }
  ```

### 19. Update Reward Received Status
- **Method**: `PUT`
- **URL**: `{{baseUrl}}/proposals/reward-received-status`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "userid": 2,
    "proposal_id": 12,
    "reward_received_status": 1
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Success",
    "proposal_id": 12,
    "reward_received_status": 1
  }
  ```

### 20. Get Proposal Detail
- **Method**: `POST`
- **URL**: `{{baseUrl}}/proposals/getProposalDetail`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "proposal_id": 12,
    "status": "accepted"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": 200,
    "resp_message": "Proposal details fetched successfully",
    "data": {
      "proposal_name": "Read Book Version 2",
      "reward_name": "1 Hour Screen Time",
      "reward_icon": "screen_time.png",
      "reward_received_status": 0,
      "proposal_status": "accepted",
      "start_datetime": "2026-06-08T10:00:00.000Z",
      "end_datetime": "2026-06-08T11:00:00.000Z",
      "createdby": "Alex Kid"
    }
  }
  ```

### 21. Track Time Interval (Ongoing proposal)
- **Method**: `POST`
- **URL**: `{{baseUrl}}/proposals/time-track`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "proposal_id": 12,
    "userid": 2,
    "start_datetime": "2026-06-08T10:00:00.000Z",
    "end_datetime": "2026-06-08T10:15:00.000Z"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Time tracking updated successfully",
    "remaining_time_to_spend": 2700,
    "break_time": 1080,
    "userid": 2,
    "proposal_id": 12,
    "proposal_status": "ongoing"
  }
  ```

### 22. Create Todo
- **Method**: `POST`
- **URL**: `{{baseUrl}}/todos`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "title": "Do Dishes",
    "description": "Clean kitchen sink"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Success"
  }
  ```

### 23. Get Todos List
- **Method**: `POST`
- **URL**: `{{baseUrl}}/todos/list`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "page": 1,
    "limit": 10
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Success",
    "data": [
      {
        "id": 1,
        "title": "Do Dishes",
        "description": "Clean kitchen sink",
        "completed": false,
        "created_at": "2026-06-08T08:00:00.000Z"
      }
    ],
    "pagination": {
      "total": 1,
      "page": 1,
      "limit": 10,
      "totalPages": 1
    }
  }
  ```

### 24. Update Todo
- **Method**: `PATCH`
- **URL**: `{{baseUrl}}/todos/1`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "completed": true
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Success"
  }
  ```

### 25. Delete Todo
- **Method**: `DELETE`
- **URL**: `{{baseUrl}}/todos/1`
- **Headers**: None
- **Payload**: None
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Success"
  }
  ```

### 26. Send FCM Push Notification
- **Method**: `POST`
- **URL**: `{{baseUrl}}/notifications/send`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "token": "d2_X_aQ-R...",
    "title": "Goal Achieved!",
    "body": "Congratulations, you finished your task!"
  }
  ```
- **Expected Response**:
  ```json
  {
    "resp_code": "000",
    "resp_message": "Success",
    "data": [
      {
        "title": "Goal Achieved!",
        "message": "Congratulations, you finished your task!"
      }
    ]
  }
  ```

### 27. Configure Mail Cron Configuration
- **Method**: `POST`
- **URL**: `{{baseUrl}}/cron/config`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "recipients": ["user@example.com"],
    "subject": "System Status Alert",
    "text": "The scheduler is running.",
    "enabled": true
  }
  ```
- **Expected Response**:
  ```json
  {
    "status": "ok",
    "message": "Cron config saved",
    "data": {
      "recipients": ["user@example.com"],
      "subject": "System Status Alert",
      "text": "The scheduler is running.",
      "enabled": true
    }
  }
  ```

### 28. Fetch Mail Cron Config
- **Method**: `GET`
- **URL**: `{{baseUrl}}/cron/config`
- **Headers**: None
- **Payload**: None
- **Expected Response**:
  ```json
  {
    "status": "ok",
    "data": {
      "recipients": ["user@example.com"],
      "subject": "System Status Alert",
      "text": "The scheduler is running.",
      "enabled": true
    }
  }
  ```

### 29. Trigger Cron Mail Instantly
- **Method**: `POST`
- **URL**: `{{baseUrl}}/cron/send-now`
- **Headers**: None
- **Payload**: None
- **Expected Response**:
  ```json
  {
    "status": "ok",
    "message": "Send triggered"
  }
  ```

### 30. Toggle Cron Running State
- **Method**: `POST`
- **URL**: `{{baseUrl}}/cron/enable`
- **Headers**:
  - `Content-Type: application/json`
- **Payload**:
  ```json
  {
    "enabled": false
  }
  ```
- **Expected Response**:
  ```json
  {
    "status": "ok",
    "enabled": false
  }
  ```

---

## API EXECUTION ORDER

To run a complete, successful integration test of the Minomp system, execute the APIs in this precise order:

```mermaid
graph TD
    A[GET /users/getCountryCode] --> B[POST /users/createUser Parent]
    B --> C[POST /users/createUser Kid]
    C --> D[POST /authantication/send_otp]
    D --> E[POST /authantication/verify_otp]
    E --> F[POST /users/login Parent]
    E --> G[POST /users/login Kid]
    G --> H[GET /proposals/getRewards]
    H --> I[POST /proposals/create]
    F -.-> J[PUT /proposals/accept-reject]
    I --> J
    J --> K[POST /proposals/time-track]
    K --> L[PUT /proposals/reward-received-status]
```

### Detailed sequence:
1. **Lookup Active Regions**: Retrieve active database configurations by requesting active country codes.
   - Endpoint: `GET /users/getCountryCode`
2. **Register Parent Account**: Provision parent account to allow kid creation mapping.
   - Endpoint: `POST /users/createUser` (role `'P'`)
3. **Register Kid Account**: Provision kid account, matching them to parent by passing parent's ID in the `connectionid` parameter.
   - Endpoint: `POST /users/createUser` (role `'C'`)
4. **Acquire Verification OTP**: Dispatch validation check to parent's email.
   - Endpoint: `POST /authantication/send_otp`
5. **Verify OTP Status**: Validate OTP token to activate registration checks.
   - Endpoint: `POST /authantication/verify_otp`
6. **Parent Authenticates**: Parent signs in to receive access tokens for proposal approvals.
   - Endpoint: `POST /users/login` (Parent credentials)
7. **Kid Authenticates**: Kid signs in to generate tasks.
   - Endpoint: `POST /users/login` (Kid credentials)
8. **Kid Fetches Available Rewards**: Kid retrieves rewards to associate with their activity.
   - Endpoint: `GET /proposals/getRewards`
9. **Kid Submits Proposal**: Kid requests a work schedule.
   - Endpoint: `POST /proposals/create`
10. **Parent Accept Proposal**: Parent signs in and approves task.
    - Endpoint: `PUT /proposals/accept-reject` (Guarded: Parent Role token required. Set `proposal_status` to `'accepted'`. The client must then trigger the task to `'ongoing'`. Note: If the client created the proposal with `'ongoing'`, it can start time tracking).
11. **Time Tracking Sessions**: Kid starts timer and posts increments.
    - Endpoint: `POST /proposals/time-track` (Repeat until remaining target time hits `0`, which completes the proposal automatically).
12. **Reward Delivery Status**: Once task is marked completed, update reward status.
    - Endpoint: `PUT /proposals/reward-received-status`

---

## TESTING GUIDE

### 1. Get Country Codes
- **Prerequisite APIs**: None.
- **Required Database Data**: Pre-seeded records in `country_codes` table (e.g. United States, India).
- **Expected Result**: Array of country code configurations.
- **Success Scenario**: HTTP status 200, array is not empty.

### 2. Register Parent User
- **Prerequisite APIs**: None.
- **Required Database Data**: None.
- **Expected Result**: Success response with status code `000` and returned user `userId`.
- **Success Scenario**: User inserted into `users` table with `role = 'P'`, and soft delete state is `0`.

### 3. Register Kid Connected to Parent
- **Prerequisite APIs**: Register Parent User (to get `connectionid`).
- **Required Database Data**: Parent record exists in `users`.
- **Expected Result**: Success response with status code `000` and child ID.
- **Success Scenario**: User inserted with `role = 'C'`, and a row is added to the `connections` table mapping Parent ID and Child ID.

### 4. Dispatch Email OTP
- **Prerequisite APIs**: User registration.
- **Required Database Data**: User account matching target email exists in database.
- **Expected Result**: Success code `000`. Email is received with 6-digit OTP code.
- **Success Scenario**: Row inserted to `otp` table mapping code, `is_used = 0`, and `expiredatetime > NOW()`.

### 5. Verify OTP
- **Prerequisite APIs**: Dispatch OTP.
- **Required Database Data**: Row exists in `otp` table.
- **Expected Result**: Success code `000` and OTP record marked used.
- **Success Scenario**: The matching row in `otp` table updates `is_used = 1`.

### 6. Reset password via Forgot Passcode
- **Prerequisite APIs**: Verify OTP.
- **Required Database Data**: User account exists in database.
- **Expected Result**: Passcode updated.
- **Success Scenario**: Hashed password updated in `users` table.

### 7. User Login
- **Prerequisite APIs**: Register User.
- **Required Database Data**: User account with credentials.
- **Expected Result**: Success response `000` returning user object, JWT access token, and refresh token.
- **Success Scenario**: User tokens columns updated in DB.

### 8. Create Kid Proposal
- **Prerequisite APIs**: Kid Login, Connection Setup.
- **Required Database Data**: Parent-child relationship exists in `connections`.
- **Expected Result**: Success response with calculated task target time and break limits.
- **Success Scenario**: Row saved in `proposals` and mapping saved in `proposal_mapping` with `'pending'` status.

### 9. Accept proposal (Parent Approved)
- **Prerequisite APIs**: Parent Login (to get Bearer token), Create Kid Proposal.
- **Required Database Data**: Row in `proposal_mapping` links Parent ID to Proposal ID.
- **Expected Result**: Success response `000` returning `proposal_status: "accepted"`.
- **Success Scenario**: Proposal and Mapping status columns update to `'accepted'`.

### 10. Track Activity Time
- **Prerequisite APIs**: Accept proposal (proposal status must be transitioned to `'ongoing'`).
- **Required Database Data**: Proposal exists in `proposals` with status `'ongoing'`.
- **Expected Result**: Spent duration recorded and remaining time decremented.
- **Success Scenario**: Session added to `time_tracking` table. If spent target is met, proposal status is set to `'completed'`.

---

## VALIDATION MATRIX

| API Name | Field | Validation Rule | Error Message / Code |
| -------- | ----- | --------------- | -------------------- |
| `/users/createUser` | `name` | Must be a non-empty string. | `"Name is required"` / `"Name must be a string"` |
| `/users/createUser` | `email` | Optional. Must end with `.com`. | `"Email must end with .com"` |
| `/users/createUser` | `password` | Required. Min length 6. | `"Password must be at least 6 characters long"` |
| `/users/createUser` | `mobileno` | Optional. Exactly 10 digits. | `"Mobile number must be exactly 10 digits"` |
| `/users/createUser` | `country_code_id` | Required if mobile number provided. Must be number. | `"Country code is required if mobile number is provided"` |
| `/users/createUser` | `role` | Required. Must be a string. | `"Role is required"` |
| `/users/find_parent_child` | `name` | Optional. Must be string. | `"Name must be a string"` |
| `/users/find_parent_child` | `email` | Optional. Valid email address. | `"Email must be a valid email address"` |
| `/users/find_parent_child` | `mobileno` | Optional. Exactly 10 digits. | `"Mobile number must be exactly 10 digits"` |
| `/users/find_parent_child` | `role` | Required. Must be string. | `"Role is required"` |
| `/users/refresh-token` | `userId` | Required. Integer. | Validation Failed |
| `/users/refresh-token` | `refreshToken` | Required. String. | Validation Failed |
| `/users/photos` | `page` / `limit` | Optional. Must be integers, min 1. | Validation Failed |
| `/authantication/send_otp` | `email` | Optional. Valid email. | Validation Failed |
| `/authantication/send_otp` | `mobileno` | Optional. String. | Validation Failed |
| `/authantication/verify_otp` | `userid` | Required. Number. | Validation Failed |
| `/authantication/verify_otp` | `otp` | Required. String. | Validation Failed |
| `/authantication/forgot_passcode` | `email` | Optional (Required if mobile is missing). | Validation Failed |
| `/authantication/forgot_passcode` | `mobileno` | Optional (Required if email is missing). | Validation Failed |
| `/authantication/forgot_passcode` | `new_password` | Required. Min length 6. | `"new_password must be longer than or equal to 6 characters"` |
| `/proposals/create` | `proposal_name` | Required. String. | Validation Failed |
| `/proposals/create` | `reward_id` | Optional. Must be integer. | `"reward_id must be an integer number"` |
| `/proposals/create` | `start_datetime` | Required. ISO date string. | `"start_datetime must be a valid ISO date string"` |
| `/proposals/create` | `end_datetime` | Required. ISO date string. | `"end_datetime must be a valid ISO date string"` |
| `/proposals/create` | `userid` | Required. Integer. | Validation Failed |
| `/proposals/proposal_list` | `page` / `rows` / `userid` / `role` | Required. Page/rows/userid must be integers. | Validation Failed |
| `/proposals/edit_proposal` | `proposal_id` / `userid` | Required. Integer. | Validation Failed |
| `/proposals/edit_proposal` | `start_datetime` / `end_datetime` | Optional. ISO Date strings. | `"start_datetime must be a valid ISO date string"` |
| `/proposals/delete_proposal` | `userid` / `proposal_id` | Required. Integer. | Validation Failed |
| `/proposals/accept-reject` | `userid` / `proposal_id` | Required. Integer. | Validation Failed |
| `/proposals/accept-reject` | `proposal_status` | Required. Must be accepted or rejected. | `"proposal_status must be either accepted or rejected"` |
| `/proposals/reward-received-status`| `userid` / `proposal_id` | Required. Integer. | Validation Failed |
| `/proposals/reward-received-status`| `reward_received_status` | Required. Must be 0 or 1. | `"reward_received_status must be 0 or 1"` |
| `/proposals/time-track` | `proposal_id` / `userid` | Required. Integer. | Validation Failed |
| `/proposals/time-track` | `start_datetime` / `end_datetime` | Required. ISO Dates. | Validation Failed |
| `/todos` | `title` | Required. String. | Validation Failed |
| `/todos/list` | `page` / `limit` | Optional. Integers, min 1. | Validation Failed |
| `/notifications/send` | `token` / `title` / `body` | Required. String. | Validation Failed |
| `/cron/config` | `recipients` | Required. Unique array of valid emails. | Validation Failed |
| `/cron/config` | `subject` / `text` | Required. String. | Validation Failed |
| `/cron/enable` | `enabled` | Required. Boolean. | Validation Failed |

---

## AUTHENTICATION MATRIX

| API Route | HTTP Method | Auth Required | Enforced Guard / Roles Allowed |
| --------- | ----------- | ------------- | ------------------------------ |
| `GET /` | `GET` | No | None |
| `/authantication/send_otp` | `POST` | No | None |
| `/authantication/verify_otp` | `POST` | No | None |
| `/authantication/forgot_passcode`| `POST` | No | None |
| `/users/createUser` | `POST` | No | None (custom validations) |
| `/users/login` | `POST` | No | Request logs middleware applied |
| `/users/getCountryCode` | `GET` | No | None |
| `/users/deleteUser/:id` | `PUT` | No | None |
| `/users/find_parent_child` | `POST` | No | None |
| `/users/refresh-token` | `POST` | No | None |
| `/users/upload-photo` | `POST` | No | Multer memory upload |
| `/users/photos` | `POST` | No | None |
| `/proposals/create` | `POST` | No | Internal connection checks |
| `/proposals/getRewards` | `GET` | No | None |
| `/proposals/proposal_list` | `POST` | No | None |
| `/proposals/edit_proposal` | `PUT` | No | None |
| `/proposals/delete_proposal` | `PUT` | No | None |
| `/proposals/accept-reject` | `PUT` | **Yes** | `AuthGuardGuard`, `ParentRoleGuard` / Role `'P'` only |
| `/proposals/reward-received-status`| `PUT` | No | None |
| `/proposals/getProposalDetail` | `POST` | No | None |
| `/proposals/time-track` | `POST` | No | Internal target verification |
| `/todos` | `POST` | No | None |
| `/todos/list` | `POST` | No | None |
| `/todos/:id` | `PATCH` | No | None |
| `/todos/:id` | `DELETE` | No | None |
| `/notifications/send` | `POST` | No | None |
| `/cron/config` | `POST` | No | None |
| `/cron/config` | `GET` | No | None |
| `/cron/send-now` | `POST` | No | None |
| `/cron/enable` | `POST` | No | None |

---

## DATABASE IMPACT MATRIX

| API Name / Route | Tables Read | Tables Written | Tables Updated | Tables Deleted |
| ---------------- | ----------- | -------------- | -------------- | -------------- |
| `GET /` | - | - | - | - |
| `POST /authantication/send_otp` | `users`, `country_codes` | `otp` | - | - |
| `POST /authantication/verify_otp` | `otp` | - | `otp` | - |
| `POST /authantication/forgot_passcode`| `users`, `country_codes` | `devices` | `users` | - |
| `POST /users/createUser` | `users`, `country_codes` | `users`, `devices`, `connections` | - | - |
| `POST /users/login` | `users`, `country_codes` | `devices` | `users` | - |
| `GET /users/getCountryCode` | `country_codes` | - | - | - |
| `PUT /users/deleteUser/:id` | `users` | - | `users` | - |
| `POST /users/find_parent_child` | `users` | - | - | - |
| `POST /users/refresh-token` | `users` | - | `users` | - |
| `POST /users/upload-photo` | `users` | `user_photos` | - | - |
| `POST /users/photos` | `user_photos` | - | - | - |
| `POST /proposals/create` | `connections`, `proposals` | `custome_rewards`, `proposals`, `proposal_mapping` | - | - |
| `GET /proposals/getRewards` | `rewards`, `custome_rewards` | - | - | - |
| `POST /proposals/proposal_list` | `proposals`, `users`, `rewards`, `custome_rewards` | - | - | - |
| `PUT /proposals/edit_proposal` | `proposals` | - | `proposals` | - |
| `PUT /proposals/delete_proposal` | `proposals` | - | `proposals` | - |
| `PUT /proposals/accept-reject` | `proposals`, `proposal_mapping` | - | `proposals`, `proposal_mapping` | - |
| `PUT /proposals/reward-received-status`| `proposals` | - | `proposals` | - |
| `POST /proposals/getProposalDetail` | `proposals`, `users`, `rewards`, `custome_rewards` | - | - | - |
| `POST /proposals/time-track` | `proposals`, `time_tracking` | `time_tracking` | `proposals` | - |
| `POST /todos` | - | `todos` | - | - |
| `POST /todos/list` | `todos` | - | - | - |
| `PATCH /todos/:id` | - | - | `todos` | - |
| `DELETE /todos/:id` | - | - | - | `todos` |
| `POST /notifications/send` | - | - | - | - |
| `POST /cron/config` | - | - | - | - |
| `GET /cron/config` | - | - | - | - |
| `POST /cron/send-now` | - | - | - | - |
| `POST /cron/enable` | - | - | - | - |

---

*End of API Documentation.*
