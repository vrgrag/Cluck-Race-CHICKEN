// Public, non-sensitive URLs surfaced in the native menu ("Privacy",
// "Support"). Ship as plaintext because they are used by the game UI —
// hiding them would look more suspicious than leaving them visible.
//
// Each URL is unique to this project (own domain). Never reuse across
// other shells under the same developer account.

const String kSiteHome = 'https://cluckrace.com';
const String kPrivacyPolicyPage = 'https://cluckrace.com/privacy-policy.html';
const String kSupportPage = 'https://cluckrace.com/support.html';
