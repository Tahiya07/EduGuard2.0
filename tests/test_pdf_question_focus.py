from ingestion import DocumentChunk
from backend.service import FrameworkService, _question_task_text


def test_task_focus_skips_shared_passage_without_domain_specific_rules():
    passage = (
        "A Bangladesh-based online marketplace connects local sellers and buyers. "
        "It handles orders, payments, and delivery records. "
    )
    assert _question_task_text(passage + "Evaluate two risks and justify one control.") == (
        "Evaluate two risks and justify one control."
    )


def test_task_focus_falls_back_when_no_directive_is_present():
    text = "A short prompt with no recognizable directive."
    assert _question_task_text(text) == text


def test_pdf_parts_are_classified_individually_but_keep_full_context_for_display():
    service = FrameworkService()
    chunk = DocumentChunk(
        chunk_id=0,
        source="exam.pdf",
        text=(
            "Question 1\n"
            "A Bangladesh-based online marketplace connects local sellers and buyers. "
            "It handles orders, payments, and delivery records.\n"
            "a. Evaluate two technical risks and justify one control.\n"
            "b. Calculate the total transaction cost from the given values."
        ),
        page=1,
        document_id="exam-1",
    )
    service._workspaces["test-session"] = {"chunks": {"public": [chunk]}}
    seen = []

    def classify(text):
        seen.append(text)
        return {"level": "Evaluate", "confidence": 0.8}

    service.classify = classify
    response = service.classify_teacher_request("test-session", "From the uploaded PDF list all questions")

    assert len(response["items"]) == 2
    assert [item["part"] for item in response["items"]] == ["a", "b"]
    assert seen == [
        "Evaluate two technical risks and justify one control.",
        "Calculate the total transaction cost from the given values.",
    ]
    assert "Bangladesh-based online marketplace" not in response["items"][0]["question"]
    assert response["items"][0]["question"] == seen[0]


def test_pdf_or_alternative_without_a_repeated_letter_is_preserved():
    service = FrameworkService()
    chunk = DocumentChunk(
        chunk_id=0, source="exam.pdf", page=2, document_id="exam-2",
        text=(
            "Question 2\nA feedback platform has four sample comments. You have been asked to convert them into features.\n"
            "a. Evaluate which representation is best for this task.\n"
            "OR\n(i) Write a different set of features for the comments.\n"
            "(ii) Explain one limitation of the alternative."
        ),
    )
    service._workspaces["test-session"] = {"chunks": {"public": [chunk]}}
    seen = []
    service.classify = lambda text: (seen.append(text) or {"level": "Evaluate", "confidence": 0.8})

    response = service.classify_teacher_request("test-session", "From the uploaded PDF list all questions")

    assert [item["part"] for item in response["items"]] == ["a", "a (OR)"]
    assert seen[0] == "Evaluate which representation is best for this task."
    assert seen[1].startswith("i) Write a different set of features")


def test_pdf_margin_letter_read_after_first_roman_task_keeps_task_in_parent_question():
    service = FrameworkService()
    chunk = DocumentChunk(
        chunk_id=0, source="exam.pdf", page=1, document_id="exam-3",
        text=(
            "Question 1\nA system processes short student responses.\n"
            "(i) Explain why a short response needs preprocessing. [3+3]\n"
            "a.\n"
            "(ii) Calculate the size of the feature space."
        ),
    )
    service._workspaces["test-session"] = {"chunks": {"public": [chunk]}}
    seen = []
    service.classify = lambda text: (seen.append(text) or {"level": "Understand", "confidence": 0.8})

    response = service.classify_teacher_request("test-session", "From the uploaded PDF list all questions")

    assert len(response["items"]) == 1
    assert response["items"][0]["part"] == "a"
    assert seen[0].startswith("i) Explain why a short response needs preprocessing.")
    assert "Calculate the size of the feature space" in seen[0]


def test_repeated_question_heading_marks_or_version_and_never_returns_shared_passage():
    service = FrameworkService()
    chunk = DocumentChunk(
        chunk_id=0, source="exam.pdf", page=1, document_id="exam-4",
        text=(
            "Question 5\nA long scenario about a digital payments application.\n"
            "a. Explain the token lifecycle from deposit to redemption.\n"
            "Question 5\nA different scenario about stablecoin types.\n"
            "a. Apply the stabilization mechanisms to classify these coins."
        ),
    )
    service._workspaces["test-session"] = {"chunks": {"public": [chunk]}}
    seen = []
    service.classify = lambda text: (seen.append(text) or {"level": "Apply", "confidence": 0.8})

    response = service.classify_teacher_request("test-session", "From the uploaded PDF list all questions")

    assert [item["part"] for item in response["items"]] == ["a", "a (alternative)"]
    assert response["items"][0]["question"] == "Explain the token lifecycle from deposit to redemption."
    assert response["items"][1]["question"] == "Apply the stabilization mechanisms to classify these coins."
    assert all("long scenario" not in item["question"] for item in response["items"])
