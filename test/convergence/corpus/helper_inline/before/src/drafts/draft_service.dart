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

import '../../models/drafts/draft.dart';
import '../../models/drafts/draft_id.dart';
import '../clock/clock_service.dart';

part '../../gen/log/drafts/draft_service.g.dart';

@Log(tag: 'draft')
abstract final class DraftLogs {
  @InfoLog('Draft created.')
  void created({required DraftId id});

  @InfoLog('Draft discarded.')
  void discarded({required DraftId id});
}

/// The messages the user started and did not send yet, while the app runs.
abstract interface class DraftService {
  /// Every draft, the one edited last first.
  Observable<List<Draft>> get drafts;

  /// Starts a draft holding [text], and gives it.
  Draft start(String text);

  /// Replaces the text of the draft [id] with [text]; an unknown id does nothing.
  void edit({required DraftId id, required String text});

  /// Throws the draft [id] away; an unknown id does nothing.
  void discard(DraftId id);
}

@Service()
final class DraftServiceImpl extends ServiceImpl implements DraftService {
  final ClockService _clock;

  DraftServiceImpl(this._clock);

  final ObservableList<Draft> _drafts = ObservableList<Draft>();
  final ObservableInt _lastId = ObservableInt(value: 0);

  @override
  Observable<List<Draft>> get drafts => _drafts.observable();

  @override
  Draft start(String text) {
    final draft = createDraft(text);
    logCreated(draft);
    return draft;
  }

  @override
  void edit({required DraftId id, required String text}) {
    final index = indexOf(id);
    if (index == -1) return;
    moveEditedFirst(index: index, text: text);
  }

  @override
  void discard(DraftId id) {
    final index = indexOf(id);
    if (index == -1) return;
    removeAt(index);
    logDiscarded(id);
  }
}

extension on DraftServiceImpl {
  Draft createDraft(String text) {
    _lastId.value++;
    final draft = Draft(id: DraftId(_lastId.value), text: text, updatedAt: _clock.now());
    _drafts.insert(index: 0, item: draft);
    return draft;
  }

  void logCreated(Draft draft) => log.draft.created(id: draft.id);

  int indexOf(DraftId id) => _drafts.value.indexWhere((draft) => draft.id == id);

  void moveEditedFirst({required int index, required String text}) {
    final draft = _drafts.removeAt(index);
    _drafts.insert(
      index: 0,
      item: Draft(id: draft.id, text: text, updatedAt: _clock.now()),
    );
  }

  void removeAt(int index) => _drafts.removeAt(index);

  void logDiscarded(DraftId id) => log.draft.discarded(id: id);
}
