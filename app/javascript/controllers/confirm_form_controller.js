import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = [
    'dialog',
    'form',
    'title',
    'message',
    'requestCommentField',
    'requestComment',
    'commentField',
    'comment',
    'confirmLabel',
    'method',
    'primaryButton',
    'dangerButton',
  ];

  open(event) {
    event.preventDefault();

    const {
      url,
      method = 'post',
      title = '',
      message = '',
      confirmLabel = '',
      danger = false,
      comment = false,
      requestComment = '',
    } = event.params;
    const isDanger = danger === true || danger === 'true';
    const showComment = comment === true || comment === 'true';
    const applicationComment = requestComment.trim();

    this.titleTarget.textContent = title;
    this.messageTarget.textContent = message;
    this.requestCommentTarget.textContent = applicationComment;
    this.requestCommentFieldTarget.hidden = applicationComment === '';
    this.formTarget.action = url;
    this.methodTarget.value = method === 'post' ? '' : method;
    this.commentFieldTarget.hidden = !showComment;
    this.commentTarget.disabled = !showComment;
    this.commentTarget.value = '';
    this.confirmLabelTargets.forEach((label) => {
      label.textContent = confirmLabel;
    });
    this.primaryButtonTarget.hidden = isDanger;
    this.dangerButtonTarget.hidden = !isDanger;
    this.primaryButtonTarget.disabled = false;
    this.dangerButtonTarget.disabled = false;

    if (!this.dialogTarget.open) {
      requestAnimationFrame(() => this.dialogTarget.showModal());
    }
  }

  submit() {
    this.primaryButtonTarget.disabled = true;
    this.dangerButtonTarget.disabled = true;
  }
}
