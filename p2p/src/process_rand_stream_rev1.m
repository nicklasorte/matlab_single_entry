function s = process_rand_stream_rev1()
%PROCESS_RAND_STREAM_REV1 A random stream unique to this process and call.
%   s = PROCESS_RAND_STREAM_REV1() returns an mt19937ar RandStream seeded
%   from a hash of a fresh UUID. Part 1 uses it for the order of locations
%   (folder_idx), receive points, and chunks, so servers started together
%   don't walk them in step. A clock seed (Seed="shuffle") gave two workers
%   started together the same seed in 38 of 40 trials (red team RT-03,
%   2026-12-19).
%
%   Built-ins: java.util.UUID, java.security.MessageDigest, RandStream.

md = java.security.MessageDigest.getInstance("SHA-256");
md.update(unicode2native(char(java.util.UUID.randomUUID().toString()), "UTF-8"));
b = typecast(md.digest(), "uint8");
seed = double(typecast(b(1:4), "uint32"));
% RANDOM: a new seed on every call. The stream sets the order of the work only, so results do not
% depend on it
s = RandStream("mt19937ar", Seed=mod(seed, 2^32 - 1));
end
