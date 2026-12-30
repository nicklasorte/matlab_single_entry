function lines = backward_compat_diff_rev1(a, b, where)
%BACKWARD_COMPAT_DIFF_REV1 Every place where two result structs differ, to the last bit.
%   lines = BACKWARD_COMPAT_DIFF_REV1(a, b) returns one line for each value of
%   struct a or b that isn't isequaln, or whose type differs, or that only one
%   of them has. Empty when they are the same.
%
%   Built-ins: isequaln (NaN equals NaN), class, fieldnames.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    a
    b
    where (1, 1) string = "results"
end
lines = strings(0, 1);
if isstruct(a) && isstruct(b) && isscalar(a) && isscalar(b)
    names = union(string(fieldnames(a)), string(fieldnames(b)));
    for name = names(:).'
        if ~isfield(a, name)
            lines(end + 1, 1) = where + "." + name + ": only in the new results"; %#ok<AGROW> short
        elseif ~isfield(b, name)
            lines(end + 1, 1) = where + "." + name + ": only in the old results"; %#ok<AGROW>
        else
            lines = [lines; backward_compat_diff_rev1(a.(name), b.(name), where + "." + name)]; %#ok<AGROW>
        end
    end
elseif ~strcmp(class(a), class(b))
    lines = where + ": " + class(a) + " became " + class(b);
elseif ~isequaln(a, b)
    lines = where + ": the values differ";
    if isnumeric(a) && isequal(size(a), size(b))
        lines = lines + sprintf(", by up to %g", max(abs(double(a(:)) - double(b(:)))));
    end
end
end
