use v5.38;
use Test::More;
use File::Basename qw(dirname);
use File::Temp qw(tempdir);

my $report    = dirname(__FILE__) . '/report.pl';
my $directory = tempdir(CLEANUP => 1);

# Returns the exit status, the log, and the summary
sub report ($status, $output, $errors = '') {
    my %text = (output => $output, errors => $errors, summary => '');
    for my $name (keys %text) {
        open my $out, '>', "$directory/$name" or die $!;
        print $out $text{$name};
        close $out or die $!;
    }
    local $ENV{GITHUB_STEP_SUMMARY} = "$directory/summary";
    open my $log, '-|', $^X, $report, $status, "$directory/output", "$directory/errors" or die $!;
    my $printed = do { local $/; <$log> };
    close $log;
    my $exit = $? >> 8;
    open my $in, '<', "$directory/summary" or die $!;
    return $exit, $printed, do { local $/; <$in> };
}

my $survived = <<'TEXT';
lib/Price.pm:5:19: survived
-       return $total >= 5000 ? 0 : 500;
+       return $total > 5000 ? 0 : 500;

3 mutants: 2 killed, 1 survived. Mutation score: 67%
TEXT

subtest 'a mutant that survives' => sub {
    my ($exit, $log, $summary) = report(1, $survived);
    is $exit, 0, 'is no failure';
    like $log, qr/^\Q$survived\E\z/m, 'is in the log';
    like $log, qr/\A::warning file=lib\/Price\.pm,line=5,title=Mutant survived::- .* 500;%0A\+ .* 500;$/m, 'after what shows it next to its line';
    like $summary, qr/\A### Mutation testing\n\n3 mutants: 2 killed, 1 survived\. Mutation score: 67%\n/, 'the summary starts with the numbers';
    like $summary, qr/^~~~diff\n\Q$survived\E~~~$/m, 'and shows the change';
};

subtest 'nothing to tell' => sub {
    my ($exit, $log, $summary) = report(0, "3 mutants: 3 killed. Mutation score: 100%\n");
    is $exit, 0, 'no failure';
    unlike $log, qr/::/, 'no warning';
    unlike $summary, qr/~~~|survived/, 'a short summary';
    like +(report(0, "The diff changes nothing that could have a mutant.\n"))[2], qr/changes nothing/, 'also without mutants';
};

subtest 'tests that cannot be used' => sub {
    my ($exit, $log, $summary) = report(2, $survived, "\nt/slow.t: it fails without mutations\n    not ok 1\n");
    is $exit, 0, 'is no failure';
    like $summary, qr/t\/slow\.t: it fails/, 'but in the summary';
};

subtest 'what does not work' => sub {
    is +(report(2, '', "test2-mutation: not a unified diff\n"))[0], 1, 'an error of the command';
    is +(report(2, '', "Can't locate B/SourceMap.pm in \@INC\n"))[0], 1, 'a module that is missing';
    is +(report(1, "lib/Price.pm:5:19: survived\n"))[0], 1, 'an output without its end';
    is +(report(139, ''))[0], 1, 'a crash';
    for my $status (124, 137) {
        my ($exit, undef, $summary) = report($status, '');
        is $exit, 0, "but not to be slow: $status";
        like $summary, qr/stopped/, 'which is in the summary';
    }
};

subtest 'text with a meaning for GitHub' => sub {
    my ($exit, $log, $summary) = report(1, "lib/A,b.pm:1:2: survived\n-   \$x % 2 ~~~~\n+   \$x * 2\n~~~~ x\n\n1 mutants: 1 survived. Mutation score: 0%\n");
    like $log, qr/file=lib\/A%2Cb\.pm,line=1,.*::-   \$x %25 2/, 'is escaped';
    like $summary, qr/^~~~~~diff$/m, 'and cannot end the block';
    ($exit, $log) = report(2, "lib/A.pm:1:2: survived: negated the condition of ?:\n    f() ? 1 : 0\n    ^\n\n1 mutants: 1 survived. Mutation score: 0%\n", "t/a.t: it fails");
    like $log, qr/^::warning file=lib\/A\.pm,line=1,title=Mutant survived%3A negated the condition of \?%3A::    f/m, 'also in the title';
};

done_testing;
