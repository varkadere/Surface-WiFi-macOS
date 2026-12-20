#include "JoinBridge.h"
#include <Security/Authorization.h>
int startJoin(const char *script, const char *mode, FILE **channel) {
    AuthorizationRef auth = NULL;
    OSStatus status = AuthorizationCreate(NULL, NULL, 0, &auth);
    if (status != errAuthorizationSuccess) return status;
    // Send only fixed commands and non-secret arguments through authorization.
    // The returned duplex channel carries the SSID, passphrase and live status.
    char *args[] = {"-p", "-c", "exec /bin/bash -p \"$1\" \"$2\" 2>&1", "SurfaceWiFi",
                    (char *)script, (char *)mode, NULL};
    status = AuthorizationExecuteWithPrivileges(auth, "/bin/bash",
        kAuthorizationFlagDefaults, args, channel);
    AuthorizationFree(auth, kAuthorizationFlagDefaults);
    return status;
}
