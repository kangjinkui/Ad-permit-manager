import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  async redirects() {
    return [
      { source: "/dashboard", destination: "/permits", permanent: false },
    ];
  },
  turbopack: {
    root: process.cwd(),
  },
  outputFileTracingIncludes: {
    "/api/permits/\\[id\\]/review/generate": ["./templates/review/*.hwpx"],
  },
};

export default nextConfig;
