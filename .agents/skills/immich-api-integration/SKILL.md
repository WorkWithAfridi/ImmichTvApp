---
name: immich-api-integration
description: Use when adding or changing Immich API requests, authentication, server capability checks, media queries, or URL composition.
---

# Immich API Integration

1. Put API code in the owning feature's `data/` directory and expose it through
   a repository interface when it is consumed by presentation state.
2. Create Dio clients with `ImmichDioFactory`; keep shared headers and retry
   policy centralized.
3. Build paths with `ServerConfig.apiEndpoint(...)` and preserve
   `ServerUrlNormalizer` behavior for `/api`, subpaths, and trailing slashes.
4. Gate optional endpoints on `ServerCapabilities`; retain a conservative
   fallback when capability discovery fails.
5. Keep server responses and auth secrets out of UI logs and safe error text.
6. Add focused tests for endpoint construction, server capability fallback,
   parsing, and user-visible error behavior.
