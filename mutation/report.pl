#!/usr/bin/env perl
# report.pl STATUS OUTPUT ERRORS
#
# Shows what test2-mutation has found: next to the lines of the pull request, in the summary of the job, and in its log.
# Only fails when test2-mutation could not do its work.
use v5.38;

my ($status, @paths) = @ARGV;
my ($output, $errors) = map { read_file($_) } @paths;

print $output, $errors;
print annotations($output);
if (my $path = $ENV{GITHUB_STEP_SUMMARY}) {
    open my $out, '>>', $path or die "$path: $!";
    print $out summary($status, $output, $errors);
    close $out or die "$path: $!";
}
exit(has_worked($status, $errors) ? 0 : 1);

# 1 is for mutants that survive, 2 also for tests that it cannot use, and 124 comes from timeout
sub has_worked ($status, $errors) { return $status =~ /\A(?:0|1|124)\z/ || $status == 2 && $errors !~ /^test2-mutation: /m }

# GitHub shows the first ten of a step
sub annotations ($output) {
    my @found;
    for my $part (split /\n\n+/, $output) {
        my ($path, $line, $what, $change) = $part =~ /\A(.+?):([0-9]+):[0-9]+: ([^\n]+)\n(.*)\z/s or next;
        my $file = escape($path) =~ s/:/%3A/gr =~ s/,/%2C/gr;
        push @found, "::warning file=$file,line=$line,title=Mutant " . escape($what) . '::' . escape($change) . "\n";
    }
    return @found;
}

sub escape ($text) { return $text =~ s/%/%25/gr =~ s/\r/%0D/gr =~ s/\n/%0A/gr }

sub summary ($status, $output, $errors) {
    my ($last) = $output =~ /([^\n]+)\n*\z/;
    my $result = !has_worked($status, $errors) ? 'It does not work here.'
        : $status == 124                       ? 'This takes too long for all that the pull request changes, and has stopped.'
        :                                        $last // '';
    my $text = "### Mutation testing\n\n$result\n\n";
    if (annotations($output)) {
        $text .= "- **survived**: the tests run this line, but do not notice the change. Some changes do no harm, and need no test.\n"
            . "- **not reached**: no test runs this line.\n\n";
    }
    $text .= block('diff', $output) if $status && $output =~ /\S/;
    $text .= "These tests cannot be used, or something else is wrong:\n\n" . block('', $errors) if $errors =~ /\S/;
    return $text;
}

# GitHub takes up to 1 MiB
sub block ($language, $text) {
    $text = substr($text, 0, 400_000) . "\n...\n" if length $text > 400_000;
    my ($longest) = sort { length $b <=> length $a } '~~', $text =~ /^\s*(~+)/mg;
    return "$longest~$language\n" . $text =~ s/\n*\z/\n/r . "$longest~\n\n";
}

sub read_file ($path) { open my $in, '<', $path or die "$path: $!"; local $/; return <$in> // '' }
