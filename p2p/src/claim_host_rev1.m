function host = claim_host_rev1()
%CLAIM_HOST_REV1 This computer's name, for a claim file. "unknown host" when Java can't tell.
%   DRAFT//PRE-DECISIONAL.
host = "unknown host";
try
    host = string(java.net.InetAddress.getLocalHost().getHostName());
catch                                              % no name service: the claim still works
end
end
