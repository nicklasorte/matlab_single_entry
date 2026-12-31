function s = p4_join_by_rev1(txt, k, n)
%P4_JOIN_BY_REV1 "; "-joined text for each index of 1 to n.
%   s = P4_JOIN_BY_REV1(txt, k, n) joins the txt whose k is 1, then 2, and so on to
%   n, each in the order given; "" where there's none. k is sorted.
%   Built-ins: unique, splitapply, strjoin.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    txt {mustBeText}
    k {mustBeInteger, mustBePositive, mustBeSameCount(k, txt)}
    n (1, 1) double {mustBeInteger, mustBeNonnegative, mustHoldIndexes(n, k)}
end
s = strings(n, 1);
if ~isempty(k)
    [u, ~, g] = unique(k(:));
    s(u) = splitapply(@(v) strjoin(v, "; "), txt(:), g);
end
end

function mustBeSameCount(k, txt)
% One index for each piece of text
if numel(k) ~= numel(txt)
    error("p2p:JoinBy", "Expected %d indexes, one for each piece of text. Got %d.", numel(txt), numel(k));
end
end

function mustHoldIndexes(n, k)
% An index above n would make the answer longer than n
if any(k(:) > n)
    error("p2p:JoinBy", "An index is %d, and there are %d groups.", max(k(:)), n);
end
end
