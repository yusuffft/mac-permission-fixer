-- Creates a minimal TCC.db with test rows.
-- Used by test.sh; fed to sqlite3 binary.
CREATE TABLE IF NOT EXISTS access (
    service TEXT NOT NULL,
    client TEXT NOT NULL,
    client_type INTEGER NOT NULL,
    auth_value INTEGER NOT NULL,
    csreq BLOB,
    PRIMARY KEY (service, client, client_type)
);

-- T5: auth_value=0 → Off
INSERT INTO access VALUES (
    'kTCCServiceScreenCapture',
    'com.test.denied',
    0,
    0,
    NULL
);

-- T5b: auth_value=1 → Off
INSERT INTO access VALUES (
    'kTCCServiceCamera',
    'com.test.unknown',
    0,
    1,
    NULL
);

-- Row for merge test: will appear in both user and system db (T13)
INSERT INTO access VALUES (
    'kTCCServiceMicrophone',
    'com.test.mergeapp',
    0,
    2,
    NULL
);

-- client_type=1 (absolute path) → NotSure, canRepair=false (T12)
INSERT INTO access VALUES (
    'kTCCServiceAccessibility',
    '/usr/local/bin/somecli',
    1,
    2,
    NULL
);

-- auth_value=3 → NotSure (T6 variant)
INSERT INTO access VALUES (
    'kTCCServiceMicrophone',
    'com.test.limited',
    0,
    3,
    NULL
);
