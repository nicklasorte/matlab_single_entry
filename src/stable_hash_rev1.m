function h = stable_hash_rev1(v)
%STABLE_HASH_REV1 A hash of a MATLAB value that is the same in every session and on every computer.
%   h = STABLE_HASH_REV1(v) returns the first 16 hex digits (lowercase char)
%   of the SHA-256 of v's bytes, laid out as below. keyHash isn't used
%   because it gives a different value in each MATLAB session for the same
%   input (checked 2026-12-21), so a hash saved in one session couldn't be
%   compared in another.
%
%   Byte layout, in order (numbers are little-endian doubles):
%     numeric or logical  'd', ndims, size, then every value as a double
%                         (column order)
%     char                'u', ndims, size, number of UTF-8 bytes, the bytes
%     string array        's', ndims, size, then each element: 'm' if
%                         missing, else as a char
%     cell array          'c', ndims, size, then each element
%     struct array        'S', ndims, size, number of fields, then for each
%                         field in sorted order its name (as a char) and
%                         its value in each element
%   Complex numbers and other types stop with single_entry:Hash.
%
%   Built-ins considered: keyHash (changes between sessions), and
%   getByteStreamFromArray (undocumented; its bytes may change between
%   releases). java.security.MessageDigest gives the SHA-256.

md = java.security.MessageDigest.getInstance("SHA-256");
add(md, v);
d = typecast(md.digest(), "uint8");
h = lower(reshape(dec2hex(d(1:8)).', 1, []));
end

function add(md, v)
% Add one value to the digest: its type, its size, then its content
if (isnumeric(v) || islogical(v)) && isreal(v)
    put(md, 'd', [ndims(v), size(v)], double(v(:)));
elseif ischar(v)
    b = unicode2native(reshape(v, 1, []), "UTF-8");
    put(md, 'u', [ndims(v), size(v), numel(b)], []);
    if ~isempty(b)                     % Java's update takes no empty array
        md.update(b);
    end
elseif isstring(v)
    put(md, 's', [ndims(v), size(v)], []);
    for k = 1:numel(v)
        if ismissing(v(k))
            md.update(uint8('m'));
        else
            add(md, char(v(k)));
        end
    end
elseif iscell(v)
    put(md, 'c', [ndims(v), size(v)], []);
    for k = 1:numel(v)
        add(md, v{k});
    end
elseif isstruct(v)
    f = sort(fieldnames(v));
    put(md, 'S', [ndims(v), size(v), numel(f)], []);
    for q = 1:numel(f)
        add(md, f{q});
        for k = 1:numel(v)
            add(md, v(k).(f{q}));
        end
    end
else
    error("single_entry:Hash", "stable_hash_rev1 can't hash a %s%s.", ...
        string(class(v)), string(repmat(' (complex)', 1, isnumeric(v) && ~isreal(v))));
end
end

function put(md, tag, header, values)
% Add a type tag, and then the numbers as bytes
md.update(uint8(tag));
md.update(typecast(double([header(:); values(:)]).', "uint8"));
end
