use strict;
use warnings;

my (%sets, %installed, %target, %observations, %issues, %ambiguous);
my ($section, $context, $expected, $rows);
my $token = qr/[A-Za-z0-9][A-Za-z0-9_.+\@\/-]*/;
my $identity = qr/(?:brew:(?:formula|app|source)|nix:package):$token:$token/;
my $version = qr/(?:$token|\?)/;

sub gap { $issues{$_[0]} = 1 }

print "Offline evidence only. Activation not authorized.\n";
gap('stdin only; no arguments') if @ARGV;
while (1) {
    $! = 0;
    my $line = <STDIN>;
    if (!defined $line) {
        gap('stdin read failed') if $!;
        last;
    }
    $line =~ s/\r?\n\z//;
    if ($line =~ /\A(installed|target|preview) ($token) ($token) ($token) ($token) (full|partial) (normal|stopped) (0|[1-9][0-9]*)\z/) {
        my ($set, $baseline, $revision, $source, $scope, $coverage, $finish, $count) =
            ($1, $2, $3, $4, $5, $6, $7, $8);
        gap("missing end for $section") if defined $section;
        print "Evidence: $line\n";
        ($section, $expected, $rows) = ($set, $count, 0);
        my $key = "$baseline $revision $scope";
        $context //= $key;
        # Repeated evidence can contradict a keep or reveal a loss. Only
        # mismatched contexts must be excluded from identity reconciliation.
        gap("duplicate $set set") if $sets{$set}++;
        if ($context ne $key) {
            gap("$set baseline/revision/scope mismatch; excluded");
            $section = 'excluded';
        }
        gap("$set $coverage/$finish") unless $coverage eq 'full' && $finish eq 'normal';
        next;
    }
    # A damaged header still ends the previous context, even without an end row.
    if ($line =~ /\A\s*(installed|target|preview)\b/) {
        gap("malformed $1 header at line $.");
        undef $section;
        next;
    }
    if (!defined $section) {
        gap("unexpected input at line $.");
        next;
    }
    if ($line eq 'end') {
        gap("$section expected $expected rows, read $rows") if $expected ne "$rows";
        undef $section;
        next;
    }
    ++$rows;
    next if $section eq 'excluded';
    if ($section eq 'installed' && $line =~ /\A($identity) ($version) (direct|dependency|unknown) ($token|\?)\z/) {
        my ($id, $old, $role, $function) = ($1, $2, $3, $4);
        $ambiguous{$id} = 1 if exists $installed{$id};
        $installed{$id} = [$old, $role, $function];
    } elsif ($section eq 'target' && $line =~ /\A($identity) ($version)\z/) {
        $ambiguous{$1} = 1 if exists $target{$1};
        $target{$1} = $2;
    } elsif ($section eq 'preview' && $line =~ /\Aerror ($token)\z/) {
        gap("preview error: $1");
    } elsif ($section eq 'preview' && $line =~ /\A($identity) (keep|remove|upgrade|downgrade|add|risk|data|skip|error|available|cache|old-version) ($token)\z/) {
        $observations{$1}{$2}{$3} = 1;
    } else {
        my ($id) = $line =~ /\A($identity)(?: |\z)/;
        $ambiguous{$id} = 1 if defined $id;
        gap("unreadable $section row at line $.");
    }
}

gap("missing end for $section") if defined $section;
for my $set (qw(installed target preview)) {
    gap("missing $set set") unless $sets{$set};
}
gap('empty inventory') unless keys %installed;

# Only canonical dotted integers of equal precision have an ordering here.
sub direction {
    my ($old, $new) = @_;
    for ($old, $new) {
        return '' unless /\A(?:0|[1-9][0-9]{0,8})(?:\.(?:0|[1-9][0-9]{0,8}))*\z/;
    }
    my @a = split /\./, $old;
    my @b = split /\./, $new;
    return '' unless @a == @b;
    for my $i (0 .. $#a) {
        return 'upgrade' if $a[$i] < $b[$i];
        return 'downgrade' if $a[$i] > $b[$i];
    }
    return '';
}

my %rank = (direct => 0, dependency => 1, unknown => 2);
my ($covered, $removed) = (0, 0);
my %all = map { $_ => 1 } (keys %installed, keys %target, keys %observations, keys %ambiguous);
sub priority { return exists $installed{$_[0]} ? $rank{$installed{$_[0]}[1]} : 3 }
for my $id (sort { priority($a) <=> priority($b) || $a cmp $b } keys %all) {
    my ($manager, $kind) = split /:/, $id;
    my $seen = $observations{$id} // {};
    my $selected = exists $target{$id};
    my $new = $target{$id} // 'not-listed';
    my $present = exists $installed{$id};
    my ($old, $role, $function) = @{$installed{$id} // ['-', '-', '-']};
    my $origin = $present ? "$role $function" : $selected ? 'target-only' : 'observation-only';
    print "$id [$origin] installed=$old target=$new\n";
    my @actions = grep { exists $seen->{$_} } qw(keep remove upgrade downgrade add);
    my $action = $actions[0] // '';
    my @why;
    push @why, 'duplicate or unreadable identity' if $ambiguous{$id};
    push @why, 'conflicting actions' if @actions > 1;
    push @why, 'no installed or selected match' unless $present || $selected;
    for my $note (sort keys %$seen) {
        my $reasons = join ', ', sort keys %{$seen->{$note}};
        print "  Evidence: $note: $reasons\n";
        push @why, "$note: $reasons" if $note eq 'skip' || $note eq 'error';
    }
    if (!$action) {
        push @why, keys %$seen ? 'no explicit outcome' : 'no observation';
    } elsif ($action eq 'remove') {
        push @why, 'removal unmatched or still selected' if !$present || $selected;
    } elsif ($action eq 'add') {
        push @why, 'addition installed or not selected' if $present || !$selected;
    } elsif (!$present || !$selected) {
        push @why, 'needs matching inventory and target';
    } elsif ($action eq 'keep') {
        push @why, 'versions disagree' if $old ne '?' && $new ne '?' && $old ne $new;
    } elsif ($kind eq 'source' || direction($old, $new) ne $action) {
        push @why, 'unsupported or inconsistent version change';
    } elsif ($manager eq 'brew' && $action eq 'upgrade') {
        push @why, 'Homebrew activation requests --no-upgrade';
    }
    my $loss = $seen->{remove} || $seen->{risk} || ($present && !$selected);
    if ($loss) {
        my $label = $seen->{remove} ? 'Explicit removal proposal' : 'Possible loss';
        print "  $label ($kind)\n";
        push @why, 'possible loss conflicts with outcome' if $seen->{risk} && $action && $action ne 'remove';
    }
    print "  Saved data at risk\n" if $seen->{data} || ($loss && $kind eq 'app');
    if ($id =~ /infinitary|firstmate/i && ($loss || @why || $seen->{data})) {
        print "  Protect Infinitary, its source and saved work\n";
    }
    if (@why) {
        print "  Unknown: ", join('; ', @why), "\n";
        gap('unresolved identities');
        next;
    }
    ++$covered if $present;
    ++$removed if $action eq 'remove';
    if ($action eq 'upgrade' || $action eq 'downgrade') {
        print "  Planned $manager $action: $old -> $new\n";
    } else {
        print "  Outcome: $action\n";
    }
}
print "$covered of ", scalar(keys %installed), " installed accounted for\n";
if (%issues) {
    print "Incomplete; totals withheld\n";
    print "- $_\n" for sort keys %issues;
    exit 1;
}
print "Complete evidence; proposed removals: $removed\n";
