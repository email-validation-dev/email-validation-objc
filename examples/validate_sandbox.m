// Validates the sandbox address accepted@sandbox.email-validation.org (free) with the key in EV_API_KEY.
//
//   EV_API_KEY=... ./validate_sandbox

#import <EmailValidationObjC/EmailValidationObjC.h>
#include <stdio.h>

int main(void) {
    @autoreleasepool {
        NSString *apiKey = NSProcessInfo.processInfo.environment[@"EV_API_KEY"];
        NSError *error = nil;
        EVAClient *client = [[EVAClient alloc] initWithAPIKey:apiKey ?: @"" options:nil error:&error];
        EVAValidationResult *result = client ? [client validateEmail:EVASandboxAddress(EVAReasonAccepted)
                                                             options:nil
                                                               error:&error]
                                             : nil;
        if (!result) {
            fprintf(stderr, "%s\n", error.description.UTF8String);
            return 1;
        }
        printf("%s %s %s\n", result.status.UTF8String, result.reason.UTF8String, result.action.UTF8String);
        return 0;
    }
}
