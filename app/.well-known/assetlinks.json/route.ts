// Served at /.well-known/assetlinks.json
// Required for Android App Links — lets OAuth / password-reset links open the native app.
//
// Set ANDROID_SHA256_CERT_FINGERPRINTS (comma-separated) in Vercel to:
//   1. Play Console → Test and release → App integrity → App signing → "App signing key certificate" SHA-256
//   2. (optional) the upload key SHA-256 from the same page, so sideloaded release builds verify too
// Format: AA:BB:CC:... (colon-separated, uppercase hex)
export async function GET() {
  const fingerprints = (process.env.ANDROID_SHA256_CERT_FINGERPRINTS ?? '')
    .split(',')
    .map((f) => f.trim())
    .filter(Boolean)

  return new Response(
    JSON.stringify([
      {
        relation: ['delegate_permission/common.handle_all_urls'],
        target: {
          namespace: 'android_app',
          package_name: 'com.squaredthought.verbatim',
          sha256_cert_fingerprints: fingerprints,
        },
      },
    ]),
    { headers: { 'Content-Type': 'application/json' } }
  )
}
