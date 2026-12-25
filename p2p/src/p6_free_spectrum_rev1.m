function [free_mhz, widest_mhz] = p6_free_spectrum_rev1(free, edges_mhz, ranges_mhz)
%P6_FREE_SPECTRUM_REV1 Free MHz and the widest free block in each area.
%   [free_mhz, widest_mhz] = P6_FREE_SPECTRUM_REV1(free, edges_mhz, ranges_mhz)
%     free        areas by channels, logical
%     edges_mhz   channels by 2; channels can overlap
%     ranges_mhz  ranges by 2: free_mhz is counted inside each
%   free_mhz is areas by ranges, and widest_mhz is areas by 1 over all channels. A
%   frequency is free when at least one free channel holds it, and it counts once.
%
%   Built-ins: unique, matrix products; the only loop is over the pieces between
%   channel edges.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    free (:, :) {mustBeA(free, "logical")}
    edges_mhz (:, 2) double {mustBeFinite}
    ranges_mhz (:, 2) double
end
x = unique(edges_mhz(:));
lo = x(1:end - 1).';
hi = x(2:end).';
holds = edges_mhz(:, 1) <= lo & edges_mhz(:, 2) >= hi;        % channels by pieces
is_free = double(free) * double(holds) > 0;                   % areas by pieces
inside = max(0, min(hi, ranges_mhz(:, 2)) - max(lo, ranges_mhz(:, 1)));   % ranges by pieces
free_mhz = double(is_free) * inside.';
run = zeros(size(free, 1), 1);
widest_mhz = run;
for k = 1:numel(lo)
    run = (run + hi(k) - lo(k)) .* is_free(:, k);
    widest_mhz = max(widest_mhz, run);
end
end
