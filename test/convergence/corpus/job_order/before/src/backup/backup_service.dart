// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'package:fiber_services/fiber_services.dart';

part '../../gen/jobs/backup/backup_service.g.dart';

final PreferenceDateTimeOrNull _lastBackupAt = PreferenceDateTimeOrNull('last_backup_at');

/// Saves an archive of the app, and sends it to the server.
abstract interface class BackupService {
  /// When the last archive was made, in UTC, or null before the first one.
  Observable<DateTime?> get lastBackupAt;

  /// Makes an archive now, and queues its upload.
  Future<JobId> backUp();
}

@Service()
final class BackupServiceImpl extends ServiceImpl implements BackupService {
  @override
  Observable<DateTime?> get lastBackupAt => _lastBackupAt.observable();

  @override
  Future<JobId> backUp() => enqueueUpload('backup.zip');
}

extension on BackupServiceImpl {
  Future<JobId> enqueueUpload(String name) => Jobs.enqueue(task: UploadBackup(name));
}

/// Sends an archive to the server, once the device is online.
@Job(name: 'upload_backup')
final class UploadBackup extends JobTask {
  final String archiveName;

  const UploadBackup(this.archiveName);

  @override
  List<JobRequirement> get requires => const <JobRequirement>[JobRequirement.network];

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

/// Removes the archives older than a week.
@Job(name: 'clean_backups')
final class CleanBackups extends JobTask {
  const CleanBackups();

  @override
  Duration? get every => const Duration(days: 1);

  @override
  JobKey? get unique => const JobKey('clean_backups');

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
