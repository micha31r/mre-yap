const backendUrl = process.env.BACKEND_URL;

if (!backendUrl) {
  throw new Error("Set BACKEND_URL to the address of the service.");
}

export const config = {
  rewrites: [
    {
      source: "/v1/:path*",
      destination: `${backendUrl}/v1/:path*`,
    },
    {
      source: "/(.*)",
      destination: "/index.html",
    },
  ],
};
