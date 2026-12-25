function s = p4_join_by_rev1(txt, k, n)
%P4_JOIN_BY_REV1 "; "-joined text for each index of 1 to n.
%   s = P4_JOIN_BY_REV1(txt, k, n) joins the txt whose k is 1, then 2, and so on to
%   n, each in the order given; "" where there's none. k is sorted.
%   Built-ins: unique, splitapply, strjoin.
%
%   DRAFT//PRE-DECISIONAL.

s = strings(n, 1);
if ~isempty(k)
    [u, ~, g] = unique(k(:));
    s(u) = splitapply(@(v) strjoin(v, "; "), txt(:), g);
end
end
