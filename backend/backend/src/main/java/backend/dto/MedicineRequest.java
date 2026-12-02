package backend.dto;

import backend.entity.ScheduleType;
import jakarta.validation.constraints.*;

import java.math.BigDecimal;

public record MedicineRequest(

        @NotBlank(message = "Medicine ka naam zaroori hai")
        @Size(max = 150, message = "Naam 150 akshar se zyada nahi ho sakta")
        String name,

        @Size(max = 150) String genericName,

        @Size(max = 100) String manufacturer,

        Integer categoryId,

        @Size(max = 10) String hsnCode,

        @NotNull(message = "GST percent zaroori hai")
        @DecimalMin(value = "0.0", message = "GST 0 se kam nahi ho sakta")
        @DecimalMax(value = "100.0", message = "GST 100 se zyada nahi ho sakta")
        BigDecimal gstPercent,

        @NotNull(message = "scheduleType zaroori hai (OTC, H, H1, X)")
        ScheduleType scheduleType,

        @Size(max = 30) String packSize,

        @NotNull(message = "reorderLevel zaroori hai")
        @Min(value = 0, message = "reorderLevel negative nahi ho sakta")
        Integer reorderLevel
) {
}
