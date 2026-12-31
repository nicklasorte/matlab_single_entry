function group = p4_shared_links_rev1(gmf)
%P4_SHARED_LINKS_REV1 Which links share a GMF number, directly or through another link.
%   group = P4_SHARED_LINKS_REV1(gmf)
%     gmf    links by 2: the GMF number at end A and at end B (string)
%   Returns a group number for each link. Links in one group move together: a
%   GMF number can only move once. Text with no digit ("", "N/A") isn't a GMF
%   number, so it's never shared.
%
%   Built-ins: graph and conncomp, with links and numbers as nodes.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    gmf (:, 2) string
end
n = size(gmf, 1);
gmf = fillmissing(gmf(:), "constant", "");
none = cellfun(@isempty, regexp(cellstr(gmf), "\d", "once"));
gmf(none) = "none " + find(none);                              % its own number each
[~, ~, number] = unique(gmf);
% ASSUMPTION: links that share a GMF number move together, and so do links joined through another
% link
G = graph([(1:n).'; (1:n).'], n + number, [], n + max([number; 0]));
group = conncomp(G).';
[~, ~, group] = unique(group(1:n), "stable");
end
