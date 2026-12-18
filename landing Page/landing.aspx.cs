using System;
using System.Net.Mail;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.UI;

public partial class landing : System.Web.UI.Page
{
    // Enquiries are delivered to this address
    private const string SupportEmail = "info@yashinfo.co.in";
    private const string SupportPhone = "+91-9717273705";

    protected void Page_Load(object sender, EventArgs e)
    {
        if (!IsPostBack)
        {
            litYear.Text = DateTime.Now.Year.ToString();
        }
    }

    protected void btnSend_Click(object sender, EventArgs e)
    {
        // Honeypot: real users never fill this hidden field
        if (!string.IsNullOrWhiteSpace(txtHp.Text))
        {
            return;
        }

        string name = Clean(txtName.Text, 80);
        string phone = Clean(txtPhone.Text, 20);
        string email = Clean(txtEmail.Text, 120);
        string service = Clean(ddlService.SelectedValue, 80);
        string message = (txtMessage.Text ?? string.Empty).Trim();
        if (message.Length > 1000) message = message.Substring(0, 1000);

        // ---- validation ----
        if (name.Length < 2)
        {
            ShowMessage("Please enter your name.", false);
            return;
        }
        if (!Regex.IsMatch(phone, @"^[0-9+\-\s]{10,15}$"))
        {
            ShowMessage("Please enter a valid phone number.", false);
            return;
        }
        if (email.Length > 0 && !IsValidEmail(email))
        {
            ShowMessage("Please enter a valid email address or leave it blank.", false);
            return;
        }
        if (message.Length < 5)
        {
            ShowMessage("Please write a short message.", false);
            return;
        }

        // ---- send mail (SMTP settings come from web.config <system.net><mailSettings>) ----
        try
        {
            var body = new StringBuilder();
            body.AppendLine("New enquiry from the Yash Infotech website");
            body.AppendLine();
            body.AppendLine("Name    : " + name);
            body.AppendLine("Phone   : " + phone);
            body.AppendLine("Email   : " + (email.Length > 0 ? email : "-"));
            body.AppendLine("Service : " + service);
            body.AppendLine("Time    : " + DateTime.Now.ToString("dd MMM yyyy, hh:mm tt"));
            body.AppendLine();
            body.AppendLine("Message :");
            body.AppendLine(message);

            using (var mail = new MailMessage())
            {
                mail.To.Add(SupportEmail);
                mail.Subject = "Website enquiry - " + service;
                mail.Body = body.ToString();
                mail.IsBodyHtml = false;
                if (email.Length > 0)
                {
                    mail.ReplyToList.Add(new MailAddress(email));
                }

                using (var smtp = new SmtpClient())
                {
                    smtp.Send(mail);
                }
            }

            ShowMessage("Thank you, " + Server.HtmlEncode(name) + "! Your enquiry has been sent. We will contact you soon.", true);
            txtName.Text = txtPhone.Text = txtEmail.Text = txtMessage.Text = string.Empty;
            ddlService.SelectedIndex = 0;
        }
        catch (Exception)
        {
            // Mail not configured / SMTP error: never show technical details to visitors
            ShowMessage("Sorry, we could not send your enquiry right now. Please call us on " + SupportPhone + " or email " + SupportEmail + ".", false);
        }
    }

    // Single-line text: trim, strip control characters (prevents header injection) and limit length
    private static string Clean(string value, int maxLength)
    {
        if (string.IsNullOrEmpty(value)) return string.Empty;
        string v = Regex.Replace(value, @"[\r\n\t\x00-\x1F]+", " ").Trim();
        return v.Length > maxLength ? v.Substring(0, maxLength) : v;
    }

    private static bool IsValidEmail(string email)
    {
        try
        {
            var addr = new MailAddress(email);
            return addr.Address == email;
        }
        catch (FormatException)
        {
            return false;
        }
    }

    private void ShowMessage(string text, bool success)
    {
        lblMsg.Text = text;
        lblMsg.CssClass = success ? "form-msg ok" : "form-msg err";

        // Stay on the contact form after the postback
        ClientScript.RegisterStartupScript(GetType(), "goContact",
            "var c=document.getElementById('contact'); if(c){c.scrollIntoView();}", true);
    }
}
