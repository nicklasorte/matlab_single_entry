function [order, link_rank] = p4_clearing_order_rev1(hit, population, number, group)
%P4_CLEARING_ORDER_REV1 Links to move to clear each area, largest population first.
%   [order, link_rank] = P4_CLEARING_ORDER_REV1(hit, population, number, group)
%     hit         areas by links, logical: a zone of the link intersects the area
%     population  of each area; equal populations go by area number
%     number      of each area
%     group       p4_shared_links_rev1's group of each link
%   A link moves at the first area in the order that it, or a link that shares a
%   GMF number with it, intersects.
%   Returns
%     link_rank   rank of the area at which each link moves; NaN if it meets none
%     order       one row per area, in rank order
%       rank, area_row (row in hit)
%       links_to_clear  links to move to clear this area alone
%       new_links       those that no earlier area already moved
%       total_links     running total of new_links
%       status          "no zone", "needs moves", or "cleared by
%                       earlier moves"
%
%   Built-ins: sortrows, accumarray, cumsum. No loop: a link's rank is the
%   lowest rank of the areas its group meets.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    hit (:, :) {mustBeA(hit, "logical")}
    population (:, 1) double {mustBeFinite}
    number (:, 1) double
    group (:, 1) double
end
[m, n] = size(hit);
if numel(population) ~= m || numel(number) ~= m || numel(group) ~= n
    error("p2p:Part4Inputs", "hit is %d areas by %d links; the populations, numbers, or groups don't fit.", m, n);
end
% ASSUMPTION: areas clear in order of population, most people first. Equal populations go by area
% number
[~, area_row] = sortrows([-population, number]);
rank_of = zeros(m, 1);
rank_of(area_row) = 1:m;

% Areas by groups, then every link of a group that meets the area
in_group = sparse(1:n, group, 1, n, max([group; 0]));
met = double(sparse(hit)) * in_group > 0;
links_to_clear = full(double(met) * full(sum(in_group, 1)).');

[a, g] = find(met);
first = accumarray(g(:), rank_of(a), [size(met, 2), 1], @min, NaN);
% OUTPUT: each link moves for the first area in the order that its group meets
link_rank = first(group);

moved = link_rank(~isnan(link_rank));
new_links = accumarray(moved(:), 1, [m, 1]);
links_to_clear = links_to_clear(area_row);
status = repmat("cleared by earlier moves", m, 1);
status(new_links > 0) = "needs moves";
status(links_to_clear == 0) = "no zone";
order = table((1:m).', area_row, links_to_clear, new_links, cumsum(new_links), status, ...
    VariableNames=["rank", "area_row", "links_to_clear", "new_links", "total_links", "status"]);
end
